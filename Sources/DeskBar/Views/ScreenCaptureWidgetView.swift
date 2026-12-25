import AppKit
import Combine

/// WinDock: the Screen Capture widget. Collapsed it is one camera button; expanded it is a
/// row of buttons: selection, window, whole screen, screen recording, text from the screen
/// (OCR), colour picker and the box with the latest captures. Every button can be switched
/// off in Settings > Widgets > Screen capture.

// MARK: - Icons

enum CaptureIconKind {
    case camera
    case selection
    case window
    case screen
    case record
    case stop
    case text
    case color
    case recents
    case note
    case previous
    case next
    case play
    case pause
}

enum CaptureIcons {
    static func image(_ kind: CaptureIconKind) -> NSImage {
        let image = NSImage(size: NSSize(width: 16, height: 16), flipped: false) { _ in
            NSColor.black.set()
            CaptureIcons.draw(kind)
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func stroke(_ path: NSBezierPath, width: CGFloat = 1.3) {
        path.lineWidth = width
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.stroke()
    }

    private static func line(from start: NSPoint, to end: NSPoint, width: CGFloat = 1.3) {
        let path = NSBezierPath()
        path.move(to: start)
        path.line(to: end)
        stroke(path, width: width)
    }

    private static func circle(center: NSPoint, radius: CGFloat) -> NSBezierPath {
        NSBezierPath(ovalIn: NSRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }

    fileprivate static func draw(_ kind: CaptureIconKind) {
        switch kind {
        case .camera:
            stroke(NSBezierPath(roundedRect: NSRect(x: 1.5, y: 2.5, width: 13, height: 9), xRadius: 2, yRadius: 2))
            NSBezierPath(roundedRect: NSRect(x: 5, y: 11, width: 6, height: 2.5), xRadius: 1, yRadius: 1).fill()
            stroke(circle(center: NSPoint(x: 8, y: 7), radius: 2.6))
        case .selection:
            let dashed = NSBezierPath(rect: NSRect(x: 2, y: 2, width: 12, height: 12))
            var pattern: [CGFloat] = [2.2, 2]
            dashed.setLineDash(&pattern, count: 2, phase: 0)
            stroke(dashed)
            line(from: NSPoint(x: 8, y: 5.5), to: NSPoint(x: 8, y: 10.5), width: 1)
            line(from: NSPoint(x: 5.5, y: 8), to: NSPoint(x: 10.5, y: 8), width: 1)
        case .window:
            stroke(NSBezierPath(roundedRect: NSRect(x: 1.5, y: 2.5, width: 13, height: 11), xRadius: 2, yRadius: 2))
            line(from: NSPoint(x: 1.5, y: 10.5), to: NSPoint(x: 14.5, y: 10.5), width: 1.1)
            for x in [3.8, 5.6, 7.4] as [CGFloat] {
                circle(center: NSPoint(x: x, y: 12), radius: 0.55).fill()
            }
        case .screen:
            stroke(NSBezierPath(roundedRect: NSRect(x: 1.5, y: 4.5, width: 13, height: 9), xRadius: 1.5, yRadius: 1.5))
            line(from: NSPoint(x: 8, y: 4.5), to: NSPoint(x: 8, y: 2.6))
            line(from: NSPoint(x: 5, y: 2.2), to: NSPoint(x: 11, y: 2.2))
        case .record:
            stroke(circle(center: NSPoint(x: 8, y: 8), radius: 6))
            circle(center: NSPoint(x: 8, y: 8), radius: 3.2).fill()
        case .stop:
            stroke(circle(center: NSPoint(x: 8, y: 8), radius: 6))
            NSBezierPath(rect: NSRect(x: 5.5, y: 5.5, width: 5, height: 5)).fill()
        case .text:
            let corners: [[NSPoint]] = [
                [NSPoint(x: 1.5, y: 5), NSPoint(x: 1.5, y: 1.5), NSPoint(x: 5, y: 1.5)],
                [NSPoint(x: 11, y: 1.5), NSPoint(x: 14.5, y: 1.5), NSPoint(x: 14.5, y: 5)],
                [NSPoint(x: 14.5, y: 11), NSPoint(x: 14.5, y: 14.5), NSPoint(x: 11, y: 14.5)],
                [NSPoint(x: 5, y: 14.5), NSPoint(x: 1.5, y: 14.5), NSPoint(x: 1.5, y: 11)]
            ]
            for points in corners {
                let path = NSBezierPath()
                path.move(to: points[0])
                path.line(to: points[1])
                path.line(to: points[2])
                stroke(path, width: 1.2)
            }
            line(from: NSPoint(x: 5.5, y: 11), to: NSPoint(x: 10.5, y: 11), width: 1.5)
            line(from: NSPoint(x: 8, y: 11), to: NSPoint(x: 8, y: 5), width: 1.5)
        case .color:
            line(from: NSPoint(x: 2.5, y: 2.5), to: NSPoint(x: 8.5, y: 8.5), width: 2.2)
            circle(center: NSPoint(x: 11, y: 11), radius: 3.2).fill()
            line(from: NSPoint(x: 8.5, y: 8.5), to: NSPoint(x: 9.8, y: 9.8), width: 3.2)
        case .note:
            circle(center: NSPoint(x: 5.5, y: 4.5), radius: 2.4).fill()
            line(from: NSPoint(x: 7.9, y: 4.8), to: NSPoint(x: 7.9, y: 13), width: 1.4)
            let flag = NSBezierPath()
            flag.move(to: NSPoint(x: 7.9, y: 13))
            flag.curve(to: NSPoint(x: 12.5, y: 9.5), controlPoint1: NSPoint(x: 8.4, y: 11.2), controlPoint2: NSPoint(x: 12.2, y: 11.4))
            stroke(flag, width: 1.4)
        case .previous:
            line(from: NSPoint(x: 3.5, y: 3.5), to: NSPoint(x: 3.5, y: 12.5), width: 1.6)
            let triangle = NSBezierPath()
            triangle.move(to: NSPoint(x: 13, y: 3.5))
            triangle.line(to: NSPoint(x: 13, y: 12.5))
            triangle.line(to: NSPoint(x: 5.8, y: 8))
            triangle.close()
            triangle.fill()
        case .next:
            line(from: NSPoint(x: 12.5, y: 3.5), to: NSPoint(x: 12.5, y: 12.5), width: 1.6)
            let triangle = NSBezierPath()
            triangle.move(to: NSPoint(x: 3, y: 3.5))
            triangle.line(to: NSPoint(x: 3, y: 12.5))
            triangle.line(to: NSPoint(x: 10.2, y: 8))
            triangle.close()
            triangle.fill()
        case .play:
            let triangle = NSBezierPath()
            triangle.move(to: NSPoint(x: 4.5, y: 2.8))
            triangle.line(to: NSPoint(x: 4.5, y: 13.2))
            triangle.line(to: NSPoint(x: 13, y: 8))
            triangle.close()
            triangle.fill()
        case .pause:
            NSBezierPath(roundedRect: NSRect(x: 3.8, y: 3, width: 3, height: 10), xRadius: 0.8, yRadius: 0.8).fill()
            NSBezierPath(roundedRect: NSRect(x: 9.2, y: 3, width: 3, height: 10), xRadius: 0.8, yRadius: 0.8).fill()
        case .recents:
            stroke(NSBezierPath(roundedRect: NSRect(x: 5, y: 5, width: 9.5, height: 8.5), xRadius: 1.5, yRadius: 1.5), width: 1.2)
            stroke(NSBezierPath(roundedRect: NSRect(x: 1.5, y: 2, width: 9.5, height: 8.5), xRadius: 1.5, yRadius: 1.5), width: 1.2)
        }
    }
}

// MARK: - Button

class CaptureToolButton: NSButton {
    var isActiveState = false {
        didSet { refresh() }
    }
    /// A fixed colour for the active state (red while recording); nil follows the widget.
    var activeTint: NSColor? {
        didSet { refresh() }
    }
    private var isHovered = false {
        didSet { refresh() }
    }
    /// Runs on a middle click.
    var middleClickHandler: (() -> Void)?

    private(set) var widthConstraint: NSLayoutConstraint?

    /// The text shown in the hover label above the button. It uses the `toolTip` name so the
    /// existing call sites keep working, but the native tooltip (which shows below, after a
    /// long wait) is never set.
    private var hoverText: String?
    override var toolTip: String? {
        get { hoverText }
        set { hoverText = newValue }
    }

    convenience init(kind: CaptureIconKind, tooltip: String) {
        self.init(image: CaptureIcons.image(kind), tooltip: tooltip)
    }

    init(image iconImage: NSImage, tooltip: String) {
        super.init(frame: .zero)
        isBordered = false
        bezelStyle = .regularSquare
        setButtonType(.momentaryChange)
        imagePosition = .imageOnly
        image = iconImage
        title = ""
        toolTip = tooltip
        wantsLayer = true
        layer?.cornerRadius = 6
        translatesAutoresizingMaskIntoConstraints = false
        setContentHuggingPriority(.required, for: .horizontal)
        let widthConstraint = widthAnchor.constraint(equalToConstant: 28)
        self.widthConstraint = widthConstraint
        NSLayoutConstraint.activate([
            widthConstraint,
            heightAnchor.constraint(equalToConstant: 28)
        ])
        NotificationCenter.default.addObserver(self, selector: #selector(widgetTintChanged(_:)), name: WidgetTint.didChange, object: nil)
        refresh()
    }

    @objc
    private func widgetTintChanged(_ notification: Notification) {
        refresh()
    }

    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        refresh()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        refresh()
    }

    /// The widget this button sits in, if any.
    private var widgetKind: TintedWidgetKind? {
        var view = superview
        while let current = view {
            if let widget = current as? WidgetTinted {
                return widget.tintedWidget
            }
            view = current.superview
        }
        return nil
    }

    /// Icon only (nil), or the icon with a text next to it.
    func setLabel(_ text: String?) {
        guard let text = text, !text.isEmpty else {
            title = ""
            imagePosition = .imageOnly
            widthConstraint?.constant = 28
            return
        }
        let font = NSFont.systemFont(ofSize: 12)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.labelColor.withAlphaComponent(0.85)
        ]
        attributedTitle = NSAttributedString(string: " " + text, attributes: attributes)
        imagePosition = .imageLeft
        let textWidth = ceil((" " + text as NSString).size(withAttributes: attributes).width)
        widthConstraint?.constant = 28 + textWidth + 2
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// The fold-in handle of the slider widgets: half as wide as a normal button.
    static let foldWidth: CGFloat = 14

    static let foldImage: NSImage = {
        let image = NSImage(size: NSSize(width: 8, height: 12), flipped: false) { _ in
            let path = NSBezierPath()
            path.move(to: NSPoint(x: 2.5, y: 2.5))
            path.line(to: NSPoint(x: 6, y: 6))
            path.line(to: NSPoint(x: 2.5, y: 9.5))
            path.lineWidth = 1.5
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            NSColor.black.setStroke()
            path.stroke()
            return true
        }
        image.isTemplate = true
        return image
    }()

    func makeFoldHandle() {
        image = Self.foldImage
        widthConstraint?.constant = Self.foldWidth
    }

    func setIcon(_ kind: CaptureIconKind) {
        image = CaptureIcons.image(kind)
    }

    /// The Porcelain key is drawn here, inset in the button, instead of on the layer.
    override func draw(_ dirtyRect: NSRect) {
        if Porcelain.isCurrent {
            let fill: NSColor
            var isGel = false
            if isActiveState, let alert = activeTint {
                fill = alert.withAlphaComponent(0.35)
            } else if isActiveState || isHovered {
                fill = Porcelain.activeKeyFill()
                isGel = true
            } else {
                fill = Porcelain.buttonFill(for: widgetKind)
            }
            Porcelain.drawKey(bounds, fill: fill, isPressed: isActiveState, flipped: isFlipped, isGel: isGel)
        }
        super.draw(dirtyRect)
    }

    private func refresh() {
        let kind = widgetKind
        needsDisplay = true
        if Porcelain.isCurrent {
            layer?.backgroundColor = NSColor.clear.cgColor
            if isActiveState, let alert = activeTint {
                contentTintColor = alert
            } else if isActiveState || isHovered {
                contentTintColor = Porcelain.activeInk
            } else {
                contentTintColor = Porcelain.ink
            }
            return
        }
        layer?.cornerRadius = 6
        let tint = kind.flatMap { WidgetTint.color(for: $0) }
        if isActiveState {
            let color = activeTint ?? tint ?? NSColor.controlAccentColor
            layer?.backgroundColor = color.withAlphaComponent(tint == nil ? 0.25 : 0.40).cgColor
            contentTintColor = color
        } else {
            var alpha: CGFloat = isHovered ? 0.24 : 0.12
            if tint != nil {
                alpha = isHovered ? 0.34 : 0.20
            }
            layer?.backgroundColor = (tint ?? NSColor.controlAccentColor).withAlphaComponent(alpha).cgColor
            contentTintColor = .secondaryLabelColor
        }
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
        isHovered = true
        HoverLabel.shared.schedule(text: hoverText, for: self)
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
        HoverLabel.shared.cancel(for: self)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func otherMouseDown(with event: NSEvent) {
        guard event.buttonNumber == 2, let middleClickHandler = middleClickHandler else {
            super.otherMouseDown(with: event)
            return
        }
        HoverLabel.shared.cancel(for: self)
        middleClickHandler()
    }
}

// MARK: - Widget

final class ScreenCaptureWidgetView: NSView, WidgetTinted, PorcelainTrayContent {
    let tintedWidget = TintedWidgetKind.screenCapture
    var porcelainTrayViews: [NSView] { stackView.arrangedSubviews.filter { !($0 is TaskbarSeparatorView) } }
    private static let separatorWidth: CGFloat = TaskbarSeparatorView.slotWidth
    private static let buttonSize: CGFloat = 28
    private static let recordingLabelWidth: CGFloat = 40
    private static let stackSpacing: CGFloat = 4
    private static let leadingInset: CGFloat = 4
    private static let widgetHeight: CGFloat = 32

    private let taskbarSettings: TaskbarSettings
    private let settings = ScreenCaptureSettings.shared
    private let service = ScreenCaptureService.shared
    private let stackView = NSStackView()
    private let separatorView = TaskbarSeparatorView()
    private let expandButton = CaptureToolButton(kind: .camera, tooltip: "Screen capture")
    private let selectionButton = CaptureToolButton(kind: .selection, tooltip: "Capture an area")
    private let windowButton = CaptureToolButton(kind: .window, tooltip: "Capture a window")
    private let screenButton = CaptureToolButton(kind: .screen, tooltip: "Capture the screen")
    private let recordButton = CaptureToolButton(kind: .record, tooltip: "Record")
    private let recordingLabel = NSTextField(labelWithString: "0:00")
    private let textButton = CaptureToolButton(kind: .text, tooltip: "Copy text from the screen")
    private let colorButton = CaptureToolButton(kind: .color, tooltip: "Pick a colour")
    private let recentsButton = CaptureToolButton(kind: .recents, tooltip: "Recent captures")
    private let collapseButton = CaptureToolButton(kind: .camera, tooltip: "Fold in")
    private var widthConstraint: NSLayoutConstraint?
    private var cancellables = Set<AnyCancellable>()

    var preferredWidthDidChange: (() -> Void)?
    var openSettingsHandler: (() -> Void)?

    init(taskbarSettings: TaskbarSettings) {
        self.taskbarSettings = taskbarSettings
        super.init(frame: .zero)

        translatesAutoresizingMaskIntoConstraints = false
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor

        configureSubviews()
        bindState()
        refresh()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize {
        isHidden ? .zero : NSSize(width: contentWidth(), height: Self.widgetHeight)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func rightMouseDown(with event: NSEvent) {
        NSMenu.popUpContextMenu(makeContextMenu(), with: event, for: self)
    }

    func preferredContentWidth() -> CGFloat {
        isHidden ? 0 : contentWidth()
    }

    // MARK: Setup

    private func configureSubviews() {
        stackView.orientation = .horizontal
        stackView.alignment = .centerY
        stackView.distribution = .fill
        stackView.spacing = Self.stackSpacing
        stackView.edgeInsets = NSEdgeInsets(top: 0, left: Self.leadingInset, bottom: 0, right: 0)
        stackView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stackView)

        recordingLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        recordingLabel.textColor = .systemRed
        recordingLabel.alignment = .center
        recordingLabel.translatesAutoresizingMaskIntoConstraints = false
        recordingLabel.widthAnchor.constraint(equalToConstant: Self.recordingLabelWidth).isActive = true

        collapseButton.makeFoldHandle()

        stackView.addArrangedSubview(separatorView)
        stackView.addArrangedSubview(expandButton)
        stackView.addArrangedSubview(selectionButton)
        stackView.addArrangedSubview(windowButton)
        stackView.addArrangedSubview(screenButton)
        stackView.addArrangedSubview(recordButton)
        stackView.addArrangedSubview(recordingLabel)
        stackView.addArrangedSubview(textButton)
        stackView.addArrangedSubview(colorButton)
        stackView.addArrangedSubview(recentsButton)
        stackView.addArrangedSubview(collapseButton)

        let widthConstraint = widthAnchor.constraint(equalToConstant: contentWidth())
        self.widthConstraint = widthConstraint
        NSLayoutConstraint.activate([
            stackView.leadingAnchor.constraint(equalTo: leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: trailingAnchor),
            stackView.topAnchor.constraint(equalTo: topAnchor),
            stackView.bottomAnchor.constraint(equalTo: bottomAnchor),
            widthConstraint,
            heightAnchor.constraint(equalToConstant: Self.widgetHeight)
        ])

        let wiring: [(CaptureToolButton, Selector)] = [
            (expandButton, #selector(expandWidget(_:))),
            (collapseButton, #selector(collapseWidget(_:))),
            (selectionButton, #selector(captureSelection(_:))),
            (windowButton, #selector(captureWindow(_:))),
            (screenButton, #selector(captureScreen(_:))),
            (recordButton, #selector(toggleRecording(_:))),
            (textButton, #selector(captureText(_:))),
            (colorButton, #selector(pickColor(_:))),
            (recentsButton, #selector(toggleRecents(_:)))
        ]
        for (button, action) in wiring {
            button.target = self
            button.action = action
        }
        let pictureButtons: [(CaptureToolButton, CaptureKind)] = [
            (selectionButton, .selection), (windowButton, .window), (screenButton, .screen)
        ]
        for (button, kind) in pictureButtons {
            button.middleClickHandler = { [weak self, weak button] in
                self?.takePicture(kind, from: button, toClipboard: true)
            }
        }
        recordButton.activeTint = .systemRed
        expandButton.activeTint = .systemRed
    }

    private func bindState() {
        settings.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    self?.refresh()
                }
            }
            .store(in: &cancellables)

        service.$isRecording
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    self?.refresh()
                }
            }
            .store(in: &cancellables)

        service.$recordingSeconds
            .receive(on: RunLoop.main)
            .sink { [weak self] seconds in
                self?.recordingLabel.stringValue = String(format: "%d:%02d", seconds / 60, seconds % 60)
            }
            .store(in: &cancellables)

        taskbarSettings.$showZoneSeparators
            .receive(on: RunLoop.main)
            .sink { [weak self] isVisible in
                self?.separatorView.isLineVisible = isVisible
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: CaptureRecentsController.visibilityChanged)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self = self else {
                    return
                }
                self.recentsButton.isActiveState = CaptureRecentsController.shared.isShown(for: self.recentsButton)
            }
            .store(in: &cancellables)
    }

    // MARK: Layout

    private var showsCollapsedLook: Bool {
        settings.collapsed || !settings.hasEnabledButton
    }

    private func refresh() {
        let collapsedLook = showsCollapsedLook
        let recording = service.isRecording

        separatorView.isLineVisible = taskbarSettings.showZoneSeparators
        expandButton.isHidden = !collapsedLook
        expandButton.isActiveState = recording && collapsedLook
        selectionButton.isHidden = collapsedLook || !settings.showSelection
        windowButton.isHidden = collapsedLook || !settings.showWindow
        screenButton.isHidden = collapsedLook || !settings.showScreen
        let recordVisible = (!collapsedLook && settings.showRecord) || recording
        recordButton.isHidden = !recordVisible
        recordButton.isActiveState = recording
        recordButton.setIcon(recording ? .stop : .record)
        recordButton.toolTip = recording ? "Stop recording" : "Record"
        recordingLabel.isHidden = !(recording && recordVisible)
        textButton.isHidden = collapsedLook || !settings.showText
        colorButton.isHidden = collapsedLook || !settings.showColor
        recentsButton.isHidden = collapsedLook || !settings.showRecents
        collapseButton.isHidden = collapsedLook

        isHidden = !settings.showWidget
        widthConstraint?.constant = contentWidth()
        invalidateIntrinsicContentSize()
        preferredWidthDidChange?()
    }

    private func contentWidth() -> CGFloat {
        guard settings.showWidget else {
            return 0
        }
        var widths: [CGFloat] = showsLeadingSeparator ? [Self.separatorWidth] : []
        let buttons: [NSView] = [
            expandButton, selectionButton, windowButton, screenButton, recordButton,
            textButton, colorButton, recentsButton, collapseButton
        ]
        for button in buttons where !button.isHidden {
            widths.append(button === collapseButton ? CaptureToolButton.foldWidth : Self.buttonSize)
        }
        if !recordingLabel.isHidden {
            widths.append(Self.recordingLabelWidth)
        }
        let spacing = CGFloat(max(widths.count - 1, 0)) * Self.stackSpacing
        return Self.leadingInset + widths.reduce(0, +) + spacing
    }


    // MARK: Group separator

    /// True while the row is unfolded (it then gets its own separator line on the left).
    var isExpandedLook: Bool {
        !showsCollapsedLook
    }

    private func foldInAfterUse() {
        if settings.collapseAfterUse && !settings.collapsed {
            settings.collapsed = true
        }
    }

    /// Slider widgets that sit next to each other share ONE separator in front of the group:
    /// `TaskbarContentView` switches this off for every widget except the first visible one.
    private var showsLeadingSeparator = true

    func setLeadingSeparatorVisible(_ visible: Bool) {
        guard showsLeadingSeparator != visible else {
            return
        }
        showsLeadingSeparator = visible
        separatorView.isHidden = !visible
        widthConstraint?.constant = contentWidth()
        invalidateIntrinsicContentSize()
    }

    // MARK: Actions

    @objc
    private func expandWidget(_ sender: Any?) {
        settings.collapsed = false
    }

    @objc
    private func collapseWidget(_ sender: Any?) {
        settings.collapsed = true
    }

    @objc
    private func captureSelection(_ sender: Any?) {
        takePicture(.selection, from: sender, toClipboard: false)
    }

    @objc
    private func captureWindow(_ sender: Any?) {
        takePicture(.window, from: sender, toClipboard: false)
    }

    @objc
    private func captureScreen(_ sender: Any?) {
        takePicture(.screen, from: sender, toClipboard: false)
    }

    private func takePicture(_ kind: CaptureKind, from sender: Any?, toClipboard: Bool) {
        // The note goes above the pressed button (the widget when chosen from a menu).
        // Its place is read now: folding in after use hides the button.
        let button: NSView = (sender as? NSView) ?? self
        let place = button.window?.convertToScreen(button.convert(button.bounds, to: nil))
        service.capture(kind, anchor: self, toClipboard: toClipboard, noteAbove: place)
        foldInAfterUse()
    }

    @objc
    private func toggleRecording(_ sender: Any?) {
        service.toggleRecording(anchor: self)
        foldInAfterUse()
    }

    @objc
    private func captureText(_ sender: Any?) {
        service.captureText(anchor: self)
        foldInAfterUse()
    }

    @objc
    private func pickColor(_ sender: Any?) {
        service.pickColor(anchor: self)
        foldInAfterUse()
    }

    @objc
    private func toggleRecents(_ sender: Any?) {
        CaptureRecentsController.shared.toggle(relativeTo: recentsButton)
    }

    @objc
    private func openFolder(_ sender: Any?) {
        service.revealFolder()
    }

    @objc
    private func openScreenshotToolbar(_ sender: Any?) {
        TaskbarClickActions.openApplication(bundleIdentifier: "com.apple.screencapture")
    }

    @objc
    private func openCaptureSettings(_ sender: Any?) {
        openSettingsHandler?()
    }

    @objc
    private func hideWidget(_ sender: Any?) {
        settings.showWidget = false
    }

    @objc
    private func copyRecentColor(_ sender: NSMenuItem) {
        if let text = sender.representedObject as? String {
            service.copyRecentColor(text, anchor: self)
        }
    }

    // MARK: Menu

    private func makeContextMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        func add(_ title: String, _ action: Selector) {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self
            menu.addItem(item)
        }

        add("Capture Selected Area", #selector(captureSelection(_:)))
        add("Capture Window", #selector(captureWindow(_:)))
        add("Capture Whole Screen", #selector(captureScreen(_:)))
        add(service.isRecording ? "Stop Recording" : "Record Screen", #selector(toggleRecording(_:)))
        menu.addItem(.separator())
        add("Copy Text from Screen", #selector(captureText(_:)))
        add("Pick Colour", #selector(pickColor(_:)))
        if !settings.recentColors.isEmpty {
            let submenu = NSMenu()
            for color in settings.recentColors {
                let item = NSMenuItem(title: color, action: #selector(copyRecentColor(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = color
                submenu.addItem(item)
            }
            let parent = NSMenuItem(title: "Recent Colours", action: nil, keyEquivalent: "")
            parent.submenu = submenu
            menu.addItem(parent)
        }
        menu.addItem(.separator())
        add("Show Capture Folder", #selector(openFolder(_:)))
        add("Open macOS Screenshot Toolbar", #selector(openScreenshotToolbar(_:)))
        menu.addItem(.separator())
        add(showsCollapsedLook ? "Expand Widget" : "Collapse Widget", showsCollapsedLook ? #selector(expandWidget(_:)) : #selector(collapseWidget(_:)))
        add("Screen Capture Settings…", #selector(openCaptureSettings(_:)))
        add("Hide Screen Capture Widget", #selector(hideWidget(_:)))
        return menu
    }
}
