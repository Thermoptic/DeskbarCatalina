import AppKit
import CoreAudio

/// WinDock: the sound panel above the tray's volume icon. From the top: what is playing
/// (previous, play/pause, next), the output devices, and the volume slider at the bottom.
/// Porcelain colours in the Porcelain themes, system colours in the others.
final class SoundPanelController {
    private var panel: SoundPanelWindow?
    private var content: SoundPanelView?
    private let media = MediaSourcesService()
    private var timer: Timer?
    private var monitors: [Any] = []
    private weak var anchor: NSView?
    private var anchorPoint = NSPoint.zero

    var didChangeVolume: (() -> Void)?

    var isShown: Bool {
        panel != nil
    }

    deinit {
        close()
    }

    func toggle(above view: NSView) {
        if isShown {
            close()
        } else {
            show(above: view)
        }
    }

    func close() {
        timer?.invalidate()
        timer = nil
        for monitor in monitors {
            NSEvent.removeMonitor(monitor)
        }
        monitors = []
        media.didChange = nil
        panel?.orderOut(nil)
        panel = nil
        content = nil
    }

    private func show(above view: NSView) {
        guard let window = view.window else {
            return
        }
        anchor = view
        let itemFrame = window.convertToScreen(view.convert(view.bounds, to: nil))
        anchorPoint = NSPoint(x: itemFrame.midX, y: window.frame.maxY + 6)

        let porcelain = Porcelain.isCurrent
        let content = SoundPanelView(porcelain: porcelain)
        content.onCommand = { [weak self] command, source in
            self?.media.send(command, to: source)
        }
        content.onVolumeChange = { [weak self] in
            self?.didChangeVolume?()
        }
        content.onOpenPreferences = { [weak self] in
            self?.close()
            SystemPreferencePane.open("Sound")
        }

        let panel = SoundPanelWindow(
            contentRect: NSRect(x: 0, y: 0, width: SoundPanelView.width, height: 100),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.onCancel = { [weak self] in self?.close() }

        if porcelain {
            panel.appearance = NSAppearance(named: .aqua)
            panel.contentView = content
        } else {
            let background = NSVisualEffectView()
            background.material = .popover
            background.state = .active
            background.maskImage = Self.cornerMask(radius: SoundPanelView.cornerRadius)
            content.autoresizingMask = [.width, .height]
            background.addSubview(content)
            panel.contentView = background
        }

        self.panel = panel
        self.content = content
        media.didChange = { [weak self] in
            self?.update()
        }
        update()
        panel.makeKeyAndOrderFront(nil)
        media.refresh()
        installMonitors()

        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            self?.update()
            self?.media.refresh()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// A stretchable rounded rectangle: the blur behind the panel only follows a mask image.
    private static func cornerMask(radius: CGFloat) -> NSImage {
        let side = radius * 2 + 1
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }

    /// Reads the current state and resizes, keeping the bottom edge in place.
    private func update() {
        guard let panel = panel, let content = content else {
            return
        }
        content.sources = media.sources
        content.reload()

        let size = NSSize(width: SoundPanelView.width, height: content.preferredHeight)
        var origin = NSPoint(x: anchorPoint.x - size.width / 2, y: anchorPoint.y)
        if let screen = anchor?.window?.screen {
            let visible = screen.visibleFrame
            origin.x = min(origin.x, visible.maxX - size.width - 8)
            origin.x = max(origin.x, visible.minX + 8)
        }
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        content.frame = NSRect(origin: .zero, size: size)
        content.needsDisplay = true
        panel.invalidateShadow()
    }

    private func installMonitors() {
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] _ in
            self?.close()
        }) {
            monitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] event -> NSEvent? in
            self?.handleLocalClick(event)
            return event
        }) {
            monitors.append(local)
        }
    }

    private func handleLocalClick(_ event: NSEvent) {
        if event.window === panel {
            return
        }
        // A click on the volume icon itself is left to toggle(), which closes the panel.
        if let anchor = anchor, event.window === anchor.window,
           anchor.bounds.contains(anchor.convert(event.locationInWindow, from: nil)) {
            return
        }
        close()
    }
}

private final class SoundPanelWindow: NSPanel {
    var onCancel: (() -> Void)?

    override var canBecomeKey: Bool {
        true
    }

    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }
}

private final class SoundPanelView: NSView {
    static let width: CGFloat = 352
    static let cornerRadius: CGFloat = 18

    private static let margin: CGFloat = 14
    private static let inset: CGFloat = 16
    private static let headerHeight: CGFloat = 16
    private static let sourceRowHeight: CGFloat = 44
    private static let sourceGap: CGFloat = 12
    private static let deviceRowHeight: CGFloat = 32
    private static let sliderHeight: CGFloat = 40

    var sources: [MediaSource] = []
    var onCommand: ((NowPlayingService.Command, MediaSource) -> Void)?
    var onVolumeChange: (() -> Void)?
    var onOpenPreferences: (() -> Void)?

    private let porcelain: Bool
    private var devices: [AudioOutputDevice] = []
    private var currentDevice: AudioDeviceID?
    private var volume: CGFloat = 0
    private var isMuted = false
    private var hitAreas: [(rect: NSRect, action: () -> Void)] = []
    private var sliderTrack = NSRect.zero
    private var isDraggingSlider = false

    init(porcelain: Bool) {
        self.porcelain = porcelain
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isFlipped: Bool {
        true
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    func reload() {
        devices = SystemAudio.outputDevices()
        currentDevice = SystemAudio.defaultOutputDevice()
        if !isDraggingSlider {
            volume = CGFloat(SystemAudio.volume() ?? 0)
        }
        isMuted = SystemAudio.isMuted()
        needsDisplay = true
    }

    private var playersHeight: CGFloat {
        guard !sources.isEmpty else {
            return 0
        }
        let count = CGFloat(sources.count)
        return 28 + count * Self.sourceRowHeight + (count - 1) * Self.sourceGap
    }

    private var devicesHeight: CGFloat {
        12 + CGFloat(max(1, devices.count)) * (Self.deviceRowHeight + 2) - 2
    }

    var preferredHeight: CGFloat {
        var height = Self.margin * 2
        if !sources.isEmpty {
            height += Self.headerHeight + 6 + playersHeight + 12
        }
        height += Self.headerHeight + 6 + devicesHeight + 12 + Self.sliderHeight
        return height
    }

    // MARK: Colours

    private var ink: NSColor { porcelain ? Porcelain.ink : .labelColor }
    private var dimInk: NSColor { porcelain ? Porcelain.rgb(0x565044) : .secondaryLabelColor }
    private var linkInk: NSColor { porcelain ? Porcelain.rgb(0x1D6468) : .linkColor }
    private var trackColor: NSColor { porcelain ? Porcelain.rgb(0xC6C2B8) : NSColor.labelColor.withAlphaComponent(0.18) }
    private var selectedFill: NSColor { porcelain ? Porcelain.rgb(0xCFE7E4) : NSColor.controlAccentColor.withAlphaComponent(0.22) }
    private var accentLight: NSColor { porcelain ? Porcelain.rgb(0x7FCAB8) : .controlAccentColor }
    private var accent: NSColor { porcelain ? Porcelain.rgb(0x2C93A8) : .controlAccentColor }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        hitAreas = []
        if porcelain {
            let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: Self.cornerRadius, yRadius: Self.cornerRadius)
            Porcelain.rgb(0xE8E6E0).setFill()
            shape.fill()
            NSColor.white.setStroke()
            shape.stroke()
        }

        let left = Self.margin
        let innerWidth = bounds.width - Self.margin * 2
        var y = Self.margin

        if !sources.isEmpty {
            drawText("Now playing", in: NSRect(x: left + Self.inset, y: y, width: 160, height: Self.headerHeight), size: 12, bold: true, color: dimInk)
            y += Self.headerHeight + 6
            let tray = NSRect(x: left, y: y, width: innerWidth, height: playersHeight)
            drawTray(tray)
            var rowY = y + 14
            for source in sources {
                drawSource(source, in: NSRect(x: left + Self.inset, y: rowY, width: innerWidth - Self.inset * 2, height: Self.sourceRowHeight))
                rowY += Self.sourceRowHeight + Self.sourceGap
            }
            y = tray.maxY + 12
        }

        drawText("Output", in: NSRect(x: left + Self.inset, y: y, width: 120, height: Self.headerHeight), size: 12, bold: true, color: dimInk)
        let link = NSRect(x: left + innerWidth - Self.inset - 150, y: y, width: 150, height: Self.headerHeight)
        drawText("Sound Preferences…", in: link, size: 12, bold: true, color: linkInk, alignment: .right)
        hitAreas.append((link, { [weak self] in self?.onOpenPreferences?() }))
        y += Self.headerHeight + 6

        let deviceTray = NSRect(x: left, y: y, width: innerWidth, height: devicesHeight)
        drawTray(deviceTray)
        var rowY = y + 6
        for device in devices {
            let row = NSRect(x: left + 6, y: rowY, width: innerWidth - 12, height: Self.deviceRowHeight)
            let selected = device.id == currentDevice
            if selected {
                selectedFill.setFill()
                NSBezierPath(roundedRect: row, xRadius: 9, yRadius: 9).fill()
            }
            drawText(device.name, in: NSRect(x: row.minX + 10, y: row.minY + 7, width: row.width - 110, height: 18), size: 13, bold: selected, color: ink)
            let kind = selected ? "Selected" : Self.transportName(device.id)
            drawText(kind, in: NSRect(x: row.maxX - 90, y: row.minY + 7, width: 80, height: 18), size: 13, bold: selected, color: ink, alignment: .right)
            let deviceID = device.id
            hitAreas.append((row, { [weak self] in
                SystemAudio.setDefaultOutputDevice(deviceID)
                self?.reload()
                self?.onVolumeChange?()
            }))
            rowY += Self.deviceRowHeight + 2
        }
        y = deviceTray.maxY + 12

        drawVolumeRow(NSRect(x: left + Self.inset, y: y, width: innerWidth - Self.inset * 2, height: Self.sliderHeight))
    }

    private func drawSource(_ source: MediaSource, in row: NSRect) {
        let cover = NSRect(x: row.minX, y: row.minY + 2, width: 40, height: 40)
        drawCover(source, in: cover)

        let nextRect = NSRect(x: row.maxX - 30, y: row.midY - 15, width: 30, height: 30)
        let playRect = NSRect(x: nextRect.minX - 42, y: row.midY - 18, width: 36, height: 36)
        let previousRect = NSRect(x: playRect.minX - 36, y: row.midY - 15, width: 30, height: 30)

        let textX = cover.maxX + 10
        let textWidth = (source.isControllable ? previousRect.minX - 10 : row.maxX) - textX
        drawText(source.title, in: NSRect(x: textX, y: row.minY + 2, width: textWidth, height: 17), size: 13, bold: true, color: ink)
        drawText(source.detail, in: NSRect(x: textX, y: row.minY + 20, width: textWidth, height: 15), size: 11, bold: false, color: dimInk)
        guard source.isControllable else {
            return
        }
        drawBar(NSRect(x: textX, y: row.minY + 39, width: textWidth, height: 4), fraction: source.progress)

        drawKey(previousRect, active: false)
        drawSkip(in: previousRect, forward: false)
        drawKey(playRect, active: source.isPlaying)
        drawPlayPause(in: playRect, playing: source.isPlaying)
        drawKey(nextRect, active: false)
        drawSkip(in: nextRect, forward: true)

        let commands: [(NSRect, NowPlayingService.Command)] = [
            (previousRect, .previous), (playRect, .togglePlayPause), (nextRect, .next)
        ]
        for (rect, command) in commands {
            hitAreas.append((rect, { [weak self] in self?.onCommand?(command, source) }))
        }
    }

    private func drawCover(_ source: MediaSource, in rect: NSRect) {
        let shape = NSBezierPath(roundedRect: rect, xRadius: 9, yRadius: 9)
        NSGraphicsContext.saveGraphicsState()
        shape.addClip()
        if let image = source.artwork {
            image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        } else {
            let start: NSColor
            let end: NSColor
            if source.kind == .system {
                start = Porcelain.rgb(0x8D3B45)
                end = Porcelain.rgb(0xD98A6A)
            } else {
                start = Porcelain.rgb(0x22332E)
                end = Porcelain.rgb(0x5F8F7C)
            }
            NSGradient(starting: start, ending: end)?.draw(in: rect, angle: 45)
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    private func drawVolumeRow(_ row: NSRect) {
        let mute = NSRect(x: row.minX, y: row.minY, width: 40, height: 40)
        drawKey(mute, active: isMuted)
        drawSpeaker(in: mute)
        hitAreas.append((mute, { [weak self] in
            SystemAudio.setMuted(!SystemAudio.isMuted())
            self?.reload()
            self?.onVolumeChange?()
        }))

        let label = NSRect(x: row.maxX - 46, y: row.midY - 9, width: 46, height: 18)
        let percent = isMuted ? "Muted" : "\(Int((volume * 100).rounded())) %"
        drawText(percent, in: label, size: 13, bold: true, color: ink, alignment: .right)

        sliderTrack = NSRect(x: mute.maxX + 14, y: row.midY - 5, width: label.minX - mute.maxX - 24, height: 10)
        drawBar(sliderTrack, fraction: volume)

        let knob = NSRect(x: sliderTrack.minX + sliderTrack.width * volume - 9, y: row.midY - 9, width: 18, height: 18)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
        shadow.shadowBlurRadius = 4
        shadow.shadowOffset = NSSize(width: 0, height: -1)
        shadow.set()
        NSColor.white.setFill()
        NSBezierPath(ovalIn: knob).fill()
        NSGraphicsContext.restoreGraphicsState()
    }

    private func drawTray(_ rect: NSRect) {
        if porcelain {
            Porcelain.drawTray(rect, fill: Porcelain.rgb(0xDCD9D2))
        } else {
            NSColor.labelColor.withAlphaComponent(0.07).setFill()
            NSBezierPath(roundedRect: rect, xRadius: 11, yRadius: 11).fill()
        }
    }

    private func drawBar(_ rect: NSRect, fraction: CGFloat) {
        let radius = rect.height / 2
        trackColor.setFill()
        NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
        guard fraction > 0 else {
            return
        }
        let filled = NSRect(x: rect.minX, y: rect.minY, width: max(rect.height, rect.width * fraction), height: rect.height)
        NSGradient(starting: accentLight, ending: accent)?.draw(in: NSBezierPath(roundedRect: filled, xRadius: radius, yRadius: radius), angle: 0)
    }

    private func drawKey(_ rect: NSRect, active: Bool) {
        let shape = NSBezierPath(roundedRect: rect, xRadius: 10, yRadius: 10)
        if active {
            let top = porcelain ? Porcelain.rgb(0x68BCAE) : NSColor.controlAccentColor
            NSGradient(starting: top, ending: accent)?.draw(in: shape, angle: 90)
            return
        }
        NSGraphicsContext.saveGraphicsState()
        if porcelain {
            let shadow = NSShadow()
            shadow.shadowColor = Porcelain.rgb(0x3C3728, alpha: 0.28)
            shadow.shadowBlurRadius = 3
            shadow.shadowOffset = NSSize(width: 0, height: -2)
            shadow.set()
            Porcelain.rgb(0xF4F2ED).setFill()
        } else {
            NSColor.labelColor.withAlphaComponent(0.12).setFill()
        }
        shape.fill()
        NSGraphicsContext.restoreGraphicsState()
    }

    private func iconColor(onActive: Bool) -> NSColor {
        guard onActive else {
            return ink
        }
        return porcelain ? Porcelain.rgb(0x06282C) : .white
    }

    private func triangle(x: CGFloat, midY: CGFloat, width: CGFloat, height: CGFloat) -> NSBezierPath {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: x, y: midY - height / 2))
        path.line(to: NSPoint(x: x + width, y: midY))
        path.line(to: NSPoint(x: x, y: midY + height / 2))
        path.close()
        return path
    }

    private func drawPlayPause(in rect: NSRect, playing: Bool) {
        iconColor(onActive: playing).setFill()
        if playing {
            NSBezierPath(rect: NSRect(x: rect.midX - 5, y: rect.midY - 6, width: 3.5, height: 12)).fill()
            NSBezierPath(rect: NSRect(x: rect.midX + 1.5, y: rect.midY - 6, width: 3.5, height: 12)).fill()
        } else {
            triangle(x: rect.midX - 4, midY: rect.midY, width: 11, height: 13).fill()
        }
    }

    private func drawSkip(in rect: NSRect, forward: Bool) {
        ink.setFill()
        let width: CGFloat = forward ? 6 : -6
        let start = rect.midX - width
        triangle(x: start, midY: rect.midY, width: width, height: 9).fill()
        triangle(x: start + width, midY: rect.midY, width: width, height: 9).fill()
    }

    private func drawSpeaker(in rect: NSRect) {
        iconColor(onActive: isMuted).setFill()
        let path = NSBezierPath()
        path.move(to: NSPoint(x: rect.midX - 8, y: rect.midY - 4))
        path.line(to: NSPoint(x: rect.midX - 3, y: rect.midY - 4))
        path.line(to: NSPoint(x: rect.midX + 4, y: rect.midY - 9))
        path.line(to: NSPoint(x: rect.midX + 4, y: rect.midY + 9))
        path.line(to: NSPoint(x: rect.midX - 3, y: rect.midY + 4))
        path.line(to: NSPoint(x: rect.midX - 8, y: rect.midY + 4))
        path.close()
        path.fill()
    }

    private func drawText(_ text: String, in rect: NSRect, size: CGFloat, bold: Bool, color: NSColor, alignment: NSTextAlignment = .left) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        paragraph.lineBreakMode = .byTruncatingTail
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: size, weight: bold ? .bold : .regular),
            .foregroundColor: color,
            .paragraphStyle: paragraph
        ]
        (text as NSString).draw(in: rect, withAttributes: attributes)
    }

    private static func transportName(_ deviceID: AudioDeviceID) -> String {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyTransportType,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMaster
        )
        var transport = UInt32(0)
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &transport) == noErr else {
            return ""
        }
        switch transport {
        case kAudioDeviceTransportTypeBuiltIn: return "Built-in"
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: return "Bluetooth"
        case kAudioDeviceTransportTypeHDMI: return "HDMI"
        case kAudioDeviceTransportTypeDisplayPort: return "DisplayPort"
        case kAudioDeviceTransportTypeUSB: return "USB"
        case kAudioDeviceTransportTypeAirPlay: return "AirPlay"
        default: return ""
        }
    }

    // MARK: Mouse

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if sliderTrack.insetBy(dx: -10, dy: -14).contains(point) {
            isDraggingSlider = true
            setVolume(at: point)
            return
        }
        hitAreas.first { $0.rect.contains(point) }?.action()
    }

    override func mouseDragged(with event: NSEvent) {
        guard isDraggingSlider else {
            return
        }
        setVolume(at: convert(event.locationInWindow, from: nil))
    }

    override func mouseUp(with event: NSEvent) {
        isDraggingSlider = false
    }

    override func scrollWheel(with event: NSEvent) {
        guard event.scrollingDeltaY != 0, event.momentumPhase.isEmpty else {
            return
        }
        var delta = event.scrollingDeltaY
        if event.isDirectionInvertedFromDevice {
            delta = -delta
        }
        let step: CGFloat = event.hasPreciseScrollingDeltas ? delta / 400 : (delta > 0 ? 0.0625 : -0.0625)
        apply(volume + step)
    }

    private func setVolume(at point: NSPoint) {
        guard sliderTrack.width > 0 else {
            return
        }
        apply((point.x - sliderTrack.minX) / sliderTrack.width)
    }

    private func apply(_ newVolume: CGFloat) {
        volume = min(1, max(0, newVolume))
        SystemAudio.setVolume(Float(volume))
        if SystemAudio.isMuted() {
            SystemAudio.setMuted(false)
        }
        isMuted = false
        needsDisplay = true
        onVolumeChange?()
    }
}
