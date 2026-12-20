import AppKit

// WinDock: the window that appears when the pointer rests on a window button
// (Settings > Hover). One shared popover for the whole taskbar:
// - Live preview, optionally with close / minimize buttons (Windows 7-10 style),
// - an info card (icon, full title, app, CPU and memory),
// - or just the full title;
// - optionally every window of the app side by side,
// - Peek (experimental): resting on a preview shows that window in place over a dimmed screen,
// - previous / play-pause / next under Music and Spotify.
// The popover stays open while the pointer moves from the button into it.

/// What the hover window can do with a window. Supplied by the task button.
struct HoverWindowActions {
    let activate: (WindowInfo) -> Void
    let close: (WindowInfo) -> Void
    let minimize: (WindowInfo) -> Void
    /// Thumbnail of a window, fitted inside a square of the given size.
    let thumbnail: (CGWindowID, CGFloat, @escaping (NSImage?) -> Void) -> Void
}

final class HoverPreviewController: NSObject, NSPopoverDelegate {
    static let shared = HoverPreviewController()

    private let popover = NSPopover()
    private weak var anchorView: NSView?
    private var closeWorkItem: DispatchWorkItem?
    private var eventMonitors: [Any] = []
    private var observers: [NSObjectProtocol] = []
    private var statsTimer: Timer?
    private var statsRows: [HoverInfoRow] = []
    private let sampler = HoverProcessSampler()

    private override init() {
        super.init()
        popover.behavior = .applicationDefined
        popover.delegate = self
    }

    var isShown: Bool {
        popover.isShown
    }

    func isAnchored(to view: NSView) -> Bool {
        popover.isShown && anchorView === view
    }

    // MARK: Showing

    func show(
        windows: [WindowInfo],
        primary: WindowInfo,
        settings: TaskbarSettings,
        actions: HoverWindowActions,
        relativeTo view: NSView
    ) {
        guard view.window != nil else {
            return
        }
        cancelClose()
        PeekOverlay.shared.hide()

        let ordered = [primary] + windows.filter { $0.id != primary.id }
        let content = makeContent(windows: ordered, primary: primary, settings: settings, actions: actions)
        let root = HoverRootView(controller: self)
        root.translatesAutoresizingMaskIntoConstraints = false
        content.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: root.topAnchor, constant: 8),
            content.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 8),
            content.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -8),
            content.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -8)
        ])
        let size = root.fittingSize
        root.frame = NSRect(origin: .zero, size: size)

        let viewController = NSViewController()
        viewController.view = root
        popover.animates = settings.hoverFades
        popover.contentViewController = viewController
        popover.contentSize = size
        anchorView = view
        popover.show(relativeTo: view.bounds, of: view, preferredEdge: .maxY)
        installMonitors()
        startStatsTimerIfNeeded()
    }

    func scheduleClose(after delay: TimeInterval = 0.3) {
        closeWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            self?.close()
        }
        closeWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
    }

    func cancelClose() {
        closeWorkItem?.cancel()
        closeWorkItem = nil
    }

    func close() {
        cancelClose()
        PeekOverlay.shared.hide()
        stopStatsTimer()
        removeMonitors()
        if popover.isShown {
            popover.performClose(nil)
        }
        anchorView = nil
    }

    func popoverDidClose(_ notification: Notification) {
        PeekOverlay.shared.hide()
        stopStatsTimer()
        removeMonitors()
        anchorView = nil
    }

    // MARK: Content

    private static let mediaBundleIDs: Set<String> = ["com.apple.Music", "com.apple.iTunes", "com.spotify.client"]

    private func makeContent(
        windows: [WindowInfo],
        primary: WindowInfo,
        settings: TaskbarSettings,
        actions: HoverWindowActions
    ) -> NSView {
        statsRows = []
        var views: [NSView] = []
        switch settings.hoverContent {
        case .livePreview, .previewWithButtons:
            let tiles = windows.prefix(6).map { window in
                HoverPreviewTile(
                    window: window,
                    size: max(120, settings.thumbnailSize),
                    showsButtons: settings.hoverContent == .previewWithButtons,
                    peeks: settings.hoverPeek,
                    actions: actions,
                    controller: self
                )
            }
            let row = NSStackView(views: Array(tiles))
            row.orientation = .horizontal
            row.alignment = .top
            row.spacing = 6
            views.append(row)
        case .infoCard:
            for window in windows.prefix(8) {
                let row = HoverInfoRow(window: window, peeks: settings.hoverPeek, actions: actions, controller: self)
                statsRows.append(row)
                views.append(row)
            }
        case .titleOnly:
            for window in windows.prefix(10) {
                views.append(HoverTitleRow(window: window, peeks: settings.hoverPeek, actions: actions, controller: self))
            }
        }

        if settings.hoverMediaControls, let bundleID = primary.bundleIdentifier, Self.mediaBundleIDs.contains(bundleID) {
            views.append(HoverMediaControls())
        }

        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 6
        return stack
    }

    // MARK: Info card statistics

    private func startStatsTimerIfNeeded() {
        stopStatsTimer()
        guard !statsRows.isEmpty else {
            return
        }
        refreshStats()
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            self?.refreshStats()
        }
        RunLoop.main.add(timer, forMode: .common)
        statsTimer = timer
    }

    private func stopStatsTimer() {
        statsTimer?.invalidate()
        statsTimer = nil
    }

    private func refreshStats() {
        for row in statsRows {
            row.updateStats(sampler.sample(pid: row.window.pid))
        }
    }

    // MARK: Dismissal

    fileprivate func pointerEnteredPopover() {
        cancelClose()
    }

    fileprivate func pointerExitedPopover() {
        scheduleClose(after: 0.35)
    }

    private func installMonitors() {
        guard eventMonitors.isEmpty else {
            return
        }
        let mouseMask: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: mouseMask.union(.keyDown), handler: { [weak self] _ in
            DispatchQueue.main.async {
                self?.close()
            }
        }) {
            eventMonitors.append(monitor)
        }
        if let monitor = NSEvent.addLocalMonitorForEvents(matching: mouseMask.union(.keyDown), handler: { [weak self] event in
            guard let self = self else {
                return event
            }
            let popoverWindow = self.popover.contentViewController?.view.window
            if event.type == .keyDown || event.window !== popoverWindow {
                self.close()
            }
            return event
        }) {
            eventMonitors.append(monitor)
        }
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.close()
        })
    }

    private func removeMonitors() {
        for monitor in eventMonitors {
            NSEvent.removeMonitor(monitor)
        }
        eventMonitors = []
        for observer in observers {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
        observers = []
    }
}

// MARK: - Root view (keeps the popover open while the pointer is inside)

private final class HoverRootView: NSView {
    private weak var controller: HoverPreviewController?

    init(controller: HoverPreviewController) {
        self.controller = controller
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        ))
    }

    override func mouseEntered(with event: NSEvent) {
        controller?.pointerEnteredPopover()
    }

    override func mouseExited(with event: NSEvent) {
        controller?.pointerExitedPopover()
    }
}

// MARK: - Shared hover behaviour for the rows and tiles

/// A clickable area that lights up under the pointer, activates its window on click and,
/// with Peek on, shows the window in place after resting on it.
fileprivate class HoverItemView: NSView {
    let window: WindowInfo
    let actions: HoverWindowActions
    weak var controller: HoverPreviewController?
    private let peeks: Bool
    private var peekWorkItem: DispatchWorkItem?

    init(window: WindowInfo, peeks: Bool, actions: HoverWindowActions, controller: HoverPreviewController) {
        self.window = window
        self.peeks = peeks
        self.actions = actions
        self.controller = controller
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 6
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        ))
    }

    override func mouseEntered(with event: NSEvent) {
        layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.10).cgColor
        guard peeks, let windowID = window.cgWindowID, windowID != 0, !window.isMinimized else {
            return
        }
        let workItem = DispatchWorkItem {
            PeekOverlay.shared.show(windowID: windowID)
        }
        peekWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: workItem)
    }

    override func mouseExited(with event: NSEvent) {
        layer?.backgroundColor = nil
        peekWorkItem?.cancel()
        peekWorkItem = nil
        PeekOverlay.shared.hide()
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        // Handled on mouse up, so a click that drifts off the item does nothing.
    }

    override func mouseUp(with event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)
        guard bounds.contains(location) else {
            return
        }
        controller?.close()
        actions.activate(window)
    }

    static func label(_ text: String, size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor = .labelColor) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = NSFont.systemFont(ofSize: size, weight: weight)
        field.textColor = color
        field.lineBreakMode = .byTruncatingTail
        return field
    }

    static func iconView(_ image: NSImage?, size: CGFloat) -> NSImageView {
        let view = NSImageView()
        view.image = image
        view.imageScaling = .scaleProportionallyUpOrDown
        view.translatesAutoresizingMaskIntoConstraints = false
        view.widthAnchor.constraint(equalToConstant: size).isActive = true
        view.heightAnchor.constraint(equalToConstant: size).isActive = true
        return view
    }

    static func displayTitle(_ window: WindowInfo) -> String {
        let title = window.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? window.appName : title
    }
}

// MARK: - Live preview tile

private final class HoverPreviewTile: HoverItemView {
    private let imageView = NSImageView()

    init(window: WindowInfo, size: CGFloat, showsButtons: Bool, peeks: Bool, actions: HoverWindowActions, controller: HoverPreviewController) {
        super.init(window: window, peeks: peeks, actions: actions, controller: controller)

        let icon = Self.iconView(window.icon, size: 16)
        let title = Self.label(Self.displayTitle(window), size: 11)
        title.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        var headerViews: [NSView] = [icon, title]
        if showsButtons {
            let spacer = NSView()
            spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
            headerViews.append(spacer)
            headerViews.append(HoverSmallButton(symbol: "–", toolTip: "Minimize") { [weak self] in
                guard let self = self else {
                    return
                }
                self.controller?.close()
                self.actions.minimize(self.window)
            })
            headerViews.append(HoverSmallButton(symbol: "✕", toolTip: "Close window", isDestructive: true) { [weak self] in
                guard let self = self else {
                    return
                }
                self.controller?.close()
                self.actions.close(self.window)
            })
        }
        let header = NSStackView(views: headerViews)
        header.orientation = .horizontal
        header.alignment = .centerY
        header.spacing = 5

        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.image = window.icon
        let box = NSView()
        box.translatesAutoresizingMaskIntoConstraints = false
        imageView.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(imageView)
        let boxHeight = (size * 0.68).rounded()
        // The app icon stands in until the capture arrives (and for minimized windows).
        let iconConstraints = [
            imageView.centerXAnchor.constraint(equalTo: box.centerXAnchor),
            imageView.centerYAnchor.constraint(equalTo: box.centerYAnchor),
            imageView.widthAnchor.constraint(equalToConstant: 56),
            imageView.heightAnchor.constraint(equalToConstant: 56)
        ]
        let fullConstraints = [
            imageView.leadingAnchor.constraint(equalTo: box.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: box.trailingAnchor),
            imageView.topAnchor.constraint(equalTo: box.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: box.bottomAnchor)
        ]
        NSLayoutConstraint.activate(iconConstraints + [
            box.widthAnchor.constraint(equalToConstant: size),
            box.heightAnchor.constraint(equalToConstant: boxHeight)
        ])

        var views: [NSView] = [header, box]
        if window.isMinimized {
            views.append(Self.label("Minimized", size: 10, color: .secondaryLabelColor))
        }
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 5
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
            header.widthAnchor.constraint(equalToConstant: size)
        ])

        guard let windowID = window.cgWindowID, windowID != 0, !window.isMinimized else {
            return
        }
        actions.thumbnail(windowID, size) { [weak self] image in
            guard let self = self, let image = image else {
                return
            }
            self.imageView.image = image
            NSLayoutConstraint.deactivate(iconConstraints)
            NSLayoutConstraint.activate(fullConstraints)
        }
    }
}

// MARK: - Info card row

fileprivate final class HoverInfoRow: HoverItemView {
    private let statsLabel = HoverItemView.label("", size: 11, color: .secondaryLabelColor)

    init(window: WindowInfo, peeks: Bool, actions: HoverWindowActions, controller: HoverPreviewController) {
        super.init(window: window, peeks: peeks, actions: actions, controller: controller)

        let icon = Self.iconView(window.icon, size: 32)
        let title = NSTextField(wrappingLabelWithString: Self.displayTitle(window))
        title.font = NSFont.systemFont(ofSize: 12, weight: .semibold)
        title.maximumNumberOfLines = 3
        title.preferredMaxLayoutWidth = 280
        title.lineBreakMode = .byTruncatingTail

        var state = window.appName
        if window.isMinimized {
            state += " · Minimized"
        } else if window.isHidden {
            state += " · Hidden"
        }
        let appLabel = Self.label(state, size: 11, color: .secondaryLabelColor)
        statsLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        statsLabel.stringValue = "CPU – · Memory –"

        let text = NSStackView(views: [title, appLabel, statsLabel])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 2
        let row = NSStackView(views: [icon, text])
        row.orientation = .horizontal
        row.alignment = .top
        row.spacing = 10
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
            widthAnchor.constraint(equalToConstant: 340)
        ])
    }

    func updateStats(_ stats: HoverProcessSampler.Stats?) {
        guard let stats = stats else {
            statsLabel.stringValue = "CPU – · Memory –"
            return
        }
        let cpu = stats.cpuPercent.map { "\(Int($0.rounded())) %" } ?? "–"
        let memory: String
        if stats.memoryMB >= 1024 {
            memory = String(format: "%.1f GB", stats.memoryMB / 1024)
        } else {
            memory = "\(Int(stats.memoryMB.rounded())) MB"
        }
        statsLabel.stringValue = "CPU \(cpu) · Memory \(memory)"
    }
}

// MARK: - Title row

private final class HoverTitleRow: HoverItemView {
    init(window: WindowInfo, peeks: Bool, actions: HoverWindowActions, controller: HoverPreviewController) {
        super.init(window: window, peeks: peeks, actions: actions, controller: controller)
        let icon = Self.iconView(window.icon, size: 16)
        let title = NSTextField(wrappingLabelWithString: Self.displayTitle(window))
        title.font = NSFont.systemFont(ofSize: 12)
        title.maximumNumberOfLines = 3
        title.preferredMaxLayoutWidth = 360
        let row = NSStackView(views: [icon, title])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 7
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4)
        ])
    }
}

// MARK: - Small buttons

private final class HoverSmallButton: NSButton {
    private let handler: () -> Void
    private let isDestructive: Bool

    init(symbol: String, toolTip: String, isDestructive: Bool = false, handler: @escaping () -> Void) {
        self.handler = handler
        self.isDestructive = isDestructive
        super.init(frame: .zero)
        isBordered = false
        title = symbol
        font = NSFont.systemFont(ofSize: 11, weight: .bold)
        self.toolTip = toolTip
        wantsLayer = true
        layer?.cornerRadius = 4
        target = self
        action = #selector(clicked(_:))
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: 20).isActive = true
        heightAnchor.constraint(equalToConstant: 18).isActive = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        ))
    }

    override func mouseEntered(with event: NSEvent) {
        layer?.backgroundColor = (isDestructive ? NSColor.systemRed : NSColor.labelColor.withAlphaComponent(0.18)).cgColor
        contentTintColor = isDestructive ? .white : nil
    }

    override func mouseExited(with event: NSEvent) {
        layer?.backgroundColor = nil
        contentTintColor = nil
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    @objc
    private func clicked(_ sender: Any?) {
        handler()
    }
}

// MARK: - Media controls (Music, Spotify)

private final class HoverMediaControls: NSStackView {
    init() {
        super.init(frame: .zero)
        orientation = .horizontal
        spacing = 14
        let buttons: [(String, String, Int32)] = [
            ("⏮", "Previous", MediaKeys.previous),
            ("⏯", "Play / Pause", MediaKeys.playPause),
            ("⏭", "Next", MediaKeys.next)
        ]
        for (symbol, tip, key) in buttons {
            let button = HoverMediaButton(symbol: symbol, toolTip: tip, key: key)
            addArrangedSubview(button)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

private final class HoverMediaButton: NSButton {
    private let key: Int32

    init(symbol: String, toolTip: String, key: Int32) {
        self.key = key
        super.init(frame: .zero)
        bezelStyle = .texturedRounded
        title = symbol
        font = NSFont.systemFont(ofSize: 14)
        self.toolTip = toolTip
        target = self
        action = #selector(clicked(_:))
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: 40).isActive = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    @objc
    private func clicked(_ sender: Any?) {
        MediaKeys.press(key)
    }
}

/// Presses the keyboard's media keys, which macOS sends to the app that plays audio
/// (Music or Spotify). Needs no extra permission beyond Accessibility.
enum MediaKeys {
    static let playPause: Int32 = 16   // NX_KEYTYPE_PLAY
    static let next: Int32 = 17        // NX_KEYTYPE_NEXT
    static let previous: Int32 = 18    // NX_KEYTYPE_PREVIOUS

    static func press(_ key: Int32) {
        for isDown in [true, false] {
            let state: Int32 = isDown ? 0xA : 0xB
            let data1 = Int((key << 16) | (state << 8))
            let event = NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(state << 8)),
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: data1,
                data2: -1
            )
            event?.cgEvent?.post(tap: .cghidEventTap)
        }
    }
}

// MARK: - Process statistics for the info card

final class HoverProcessSampler {
    struct Stats {
        let cpuPercent: Double?
        let memoryMB: Double
    }

    private var previous: [pid_t: (cpuTime: UInt64, time: TimeInterval)] = [:]

    func sample(pid: pid_t) -> Stats? {
        var info = proc_taskinfo()
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            proc_pidinfo(pid, PROC_PIDTASKINFO, 0, pointer, Int32(MemoryLayout<proc_taskinfo>.size))
        }
        guard result == MemoryLayout<proc_taskinfo>.size else {
            return nil
        }
        let cpuTime = info.pti_total_user + info.pti_total_system
        let now = ProcessInfo.processInfo.systemUptime
        var cpuPercent: Double?
        if let last = previous[pid], now > last.time, cpuTime >= last.cpuTime {
            let elapsed = (now - last.time) * 1_000_000_000
            cpuPercent = min(max(Double(cpuTime - last.cpuTime) / elapsed * 100, 0), 999)
        }
        previous[pid] = (cpuTime, now)
        return Stats(cpuPercent: cpuPercent, memoryMB: Double(info.pti_resident_size) / 1_048_576)
    }
}

// MARK: - Peek (experimental)

/// Shows one window at its real place and size over a dimmed screen, like Aero Peek.
/// macOS does not let another app make windows transparent, so DeskBar captures the
/// window and draws it on a dimmed overlay just below the taskbar.
final class PeekOverlay {
    static let shared = PeekOverlay()

    private var window: NSWindow?

    func show(windowID: CGWindowID) {
        guard
            let info = (CGWindowListCopyWindowInfo([.optionIncludingWindow], windowID) as? [[String: Any]])?.first,
            let boundsDictionary = info[kCGWindowBounds as String] as? NSDictionary,
            let bounds = CGRect(dictionaryRepresentation: boundsDictionary as CFDictionary),
            let image = CGWindowListCreateImage(.null, .optionIncludingWindow, windowID, [.boundsIgnoreFraming, .bestResolution]),
            image.width > 1, image.height > 1,
            let primaryHeight = NSScreen.screens.first?.frame.height
        else {
            return
        }

        // CoreGraphics uses a top-left origin on the main screen; AppKit bottom-left.
        let windowFrame = NSRect(x: bounds.origin.x, y: primaryHeight - bounds.origin.y - bounds.height, width: bounds.width, height: bounds.height)
        let screen = NSScreen.screens.first { $0.frame.intersects(windowFrame) } ?? NSScreen.main
        guard let screenFrame = screen?.frame else {
            return
        }

        let overlay = window ?? makeWindow()
        overlay.setFrame(screenFrame, display: false)
        let content = NSView(frame: NSRect(origin: .zero, size: screenFrame.size))
        content.wantsLayer = true
        content.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.55).cgColor
        let imageLayer = CALayer()
        imageLayer.contents = image
        imageLayer.contentsGravity = .resize
        imageLayer.frame = NSRect(
            x: windowFrame.minX - screenFrame.minX,
            y: windowFrame.minY - screenFrame.minY,
            width: windowFrame.width,
            height: windowFrame.height
        )
        imageLayer.shadowOpacity = 0.6
        imageLayer.shadowRadius = 18
        imageLayer.shadowOffset = CGSize(width: 0, height: -6)
        content.layer?.addSublayer(imageLayer)
        overlay.contentView = content
        overlay.alphaValue = 0
        overlay.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            overlay.animator().alphaValue = 1
        }
        window = overlay
    }

    func hide() {
        window?.orderOut(nil)
    }

    private func makeWindow() -> NSWindow {
        let overlay = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: true)
        overlay.isOpaque = false
        overlay.backgroundColor = .clear
        overlay.ignoresMouseEvents = true
        overlay.hasShadow = false
        // Just below the taskbar (statusBar level), so the taskbar and the preview stay on top.
        overlay.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue - 1)
        overlay.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        overlay.isReleasedWhenClosed = false
        return overlay
    }
}
