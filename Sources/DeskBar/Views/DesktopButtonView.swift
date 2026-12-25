import AppKit
import ApplicationServices
import Combine

/// WinDock: "show desktop" button at the far right of the taskbar, right of the clock.
/// Same size as the Start button. Icon and action come from Settings > Widgets.
final class DesktopButtonView: NSView {
    var preferredWidthDidChange: (() -> Void)?

    private static let buttonWidth: CGFloat = 36
    private static let buttonHeight: CGFloat = 32
    private static let iconSize: CGFloat = 28

    private let settings: TaskbarSettings
    private let iconView = NSImageView()
    private var iconSizeConstraints: [NSLayoutConstraint] = []
    private var trackingAreaRef: NSTrackingArea?
    private var cancellables = Set<AnyCancellable>()
    private var isHovered = false {
        didSet {
            updateBackgroundColor()
        }
    }

    init(settings: TaskbarSettings) {
        self.settings = settings
        super.init(frame: .zero)

        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 8
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.imageScaling = .scaleProportionallyUpOrDown
        addSubview(iconView)
        iconSizeConstraints = [
            iconView.widthAnchor.constraint(equalToConstant: Self.iconSize),
            iconView.heightAnchor.constraint(equalToConstant: Self.iconSize)
        ]
        NSLayoutConstraint.activate(iconSizeConstraints + [
            iconView.centerXAnchor.constraint(equalTo: centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
        // Posted when the theme changes too.
        NotificationCenter.default.addObserver(self, selector: #selector(themeDidChange(_:)), name: WidgetTint.didChange, object: nil)

        applySettings()

        let changes: [AnyPublisher<Void, Never>] = [
            settings.$showDesktopButton.map { _ in () }.eraseToAnyPublisher(),
            settings.$desktopButtonIcon.map { _ in () }.eraseToAnyPublisher(),
            settings.$clickActions.map { _ in () }.eraseToAnyPublisher()
        ]
        Publishers.MergeMany(changes)
            .dropFirst(changes.count)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self = self else {
                    return
                }
                let wasHidden = self.isHidden
                self.applySettings()
                if wasHidden != self.isHidden {
                    self.preferredWidthDidChange?()
                }
            }
            .store(in: &cancellables)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func preferredContentWidth() -> CGFloat {
        isHidden ? 0 : Self.buttonWidth
    }

    override var intrinsicContentSize: NSSize {
        isHidden ? .zero : NSSize(width: Self.buttonWidth, height: Self.buttonHeight)
    }

    private func applySettings() {
        isHidden = !settings.showDesktopButton
        iconView.image = Self.icon(for: settings.desktopButtonIcon)
        applyTheme()
        toolTip = TaskbarClickActions.title(
            for: settings.clickAction(.desktopButton, .left),
            target: .desktopButton,
            button: .left
        )
        invalidateIntrinsicContentSize()
        superview?.needsLayout = true
    }

    @objc
    private func themeDidChange(_ notification: Notification) {
        applyTheme()
    }

    /// Porcelain: the icon gets the ink colour and the same visual size as its neighbours.
    private func applyTheme() {
        let porcelain = Porcelain.isCurrent
        iconView.contentTintColor = porcelain ? Porcelain.ink : nil
        for constraint in iconSizeConstraints {
            constraint.constant = porcelain ? 24 : Self.iconSize
        }
    }

    // MARK: Mouse

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingAreaRef = trackingAreaRef {
            removeTrackingArea(trackingAreaRef)
        }
        let trackingAreaRef = NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(trackingAreaRef)
        self.trackingAreaRef = trackingAreaRef
    }

    override func mouseEntered(with event: NSEvent) {
        isHovered = true
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        guard !event.modifierFlags.contains(.control) else {
            showContextMenu(with: event)
            return
        }
        performClickAction(settings.clickAction(.desktopButton, .left), button: .left, event: event)
    }

    override func rightMouseDown(with event: NSEvent) {
        performClickAction(settings.clickAction(.desktopButton, .right), button: .right, event: event)
    }

    override func otherMouseDown(with event: NSEvent) {
        guard event.buttonNumber == 2 else {
            super.otherMouseDown(with: event)
            return
        }
        performClickAction(settings.clickAction(.desktopButton, .middle), button: .middle, event: event)
    }

    /// Settings > Shortcuts > Desktop button.
    private func performClickAction(_ action: TaskbarClickAction, button: ClickButton, event: NSEvent) {
        switch action {
        case .defaultBehavior:
            switch button {
            case .left, .doubleClick:
                IconClickFeedback.show(on: iconView)
                DesktopActions.shared.perform(.minimizeAll)
            case .right:
                showContextMenu(with: event)
            case .middle:
                break
            }
        default:
            IconClickFeedback.show(on: iconView)
            TaskbarClickActions.performGlobal(action, settings: settings, from: self)
        }
    }

    private func showContextMenu(with event: NSEvent) {
        let menu = NSMenu()
        menu.autoenablesItems = false

        let settingsItem = NSMenuItem(title: "Desktop Button Shortcuts…", action: #selector(openSettings(_:)), keyEquivalent: "")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let hideItem = NSMenuItem(title: "Hide Desktop Button", action: #selector(hideButton(_:)), keyEquivalent: "")
        hideItem.target = self
        menu.addItem(hideItem)

        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    @objc
    private func openSettings(_ sender: Any?) {
        TaskbarClickActions.openSettingsHandler?()
    }

    @objc
    private func hideButton(_ sender: Any?) {
        settings.showDesktopButton = false
    }

    private func updateBackgroundColor() {
        layer?.backgroundColor = resolvedCGColor(isHovered ? TaskbarTheme.subtleFill(0.1) : NSColor.clear)
    }

    // MARK: Names and icons (also used by Settings)

    static func title(for action: DesktopButtonAction) -> String {
        switch action {
        case .minimizeAll: return "Minimize all windows"
        case .hideAllApps: return "Hide all apps"
        case .hideOtherApps: return "Hide other apps"
        case .showDesktop: return "Show desktop (windows slide aside)"
        case .missionControl: return "Mission Control"
        }
    }

    static func title(for icon: DesktopButtonIcon) -> String {
        switch icon {
        case .desktop: return "Desktop"
        case .stackedWindows: return "Windows going down"
        case .cornerStrip: return "Corner strip"
        case .appleLogo: return "Apple logo"
        }
    }

    static func icon(for icon: DesktopButtonIcon) -> NSImage {
        switch icon {
        case .desktop:
            return StartButton.drawnTemplate { rect in
                // Monitor: screen outline, neck and foot.
                let screen = NSRect(x: rect.minX + 5, y: rect.minY + 10, width: rect.width - 10, height: rect.height - 16)
                let outline = NSBezierPath(roundedRect: screen, xRadius: 2, yRadius: 2)
                outline.lineWidth = 2
                outline.stroke()
                NSBezierPath(rect: NSRect(x: rect.midX - 1.5, y: rect.minY + 6, width: 3, height: 4)).fill()
                NSBezierPath(roundedRect: NSRect(x: rect.midX - 6, y: rect.minY + 4.5, width: 12, height: 2), xRadius: 1, yRadius: 1).fill()
            }
        case .stackedWindows:
            return StartButton.drawnTemplate { rect in
                // Two overlapping windows and a down arrow.
                let back = NSBezierPath(roundedRect: NSRect(x: rect.minX + 9, y: rect.minY + 13, width: 13, height: 9), xRadius: 1.5, yRadius: 1.5)
                back.lineWidth = 1.5
                back.stroke()
                let front = NSRect(x: rect.minX + 5, y: rect.minY + 9, width: 13, height: 9)
                // Erase the back window where the front one overlaps it.
                let previousOperation = NSGraphicsContext.current?.compositingOperation ?? .sourceOver
                NSGraphicsContext.current?.compositingOperation = .clear
                NSBezierPath(roundedRect: front, xRadius: 1.5, yRadius: 1.5).fill()
                NSGraphicsContext.current?.compositingOperation = previousOperation
                let frontPath = NSBezierPath(roundedRect: front, xRadius: 1.5, yRadius: 1.5)
                frontPath.lineWidth = 1.5
                frontPath.stroke()
                let arrow = NSBezierPath()
                arrow.move(to: NSPoint(x: rect.midX - 4, y: rect.minY + 6))
                arrow.line(to: NSPoint(x: rect.midX + 4, y: rect.minY + 6))
                arrow.line(to: NSPoint(x: rect.midX, y: rect.minY + 2))
                arrow.close()
                arrow.fill()
            }
        case .cornerStrip:
            return StartButton.drawnTemplate { rect in
                // A thin bar: the Windows 10 "Show desktop" strip.
                let bar = NSRect(x: rect.midX - 1, y: rect.minY + 4, width: 2, height: rect.height - 8)
                NSBezierPath(roundedRect: bar, xRadius: 1, yRadius: 1).fill()
            }
        case .appleLogo:
            return StartButton.appleLogoIcon()
        }
    }
}

/// WinDock: the desktop button's actions. Minimize/hide remember what they touched, so the
/// next click restores exactly those windows/apps, as in Windows.
final class DesktopActions {
    static let shared = DesktopActions()

    private struct MinimizedWindow {
        let pid: pid_t
        let element: AXUIElement
    }

    private var minimizedByUs: [MinimizedWindow] = []
    private var hiddenByUs: [NSRunningApplication] = []
    private var isWorking = false
    private let workQueue = DispatchQueue(label: "com.deskbar.desktop-actions", qos: .userInitiated, attributes: .concurrent)

    func perform(_ action: DesktopButtonAction) {
        switch action {
        case .minimizeAll:
            toggleMinimizeAll()
        case .hideAllApps:
            toggleHide(keepingFrontmost: false)
        case .hideOtherApps:
            toggleHide(keepingFrontmost: true)
        case .showDesktop:
            openMissionControl(arguments: ["1"])
        case .missionControl:
            openMissionControl(arguments: [])
        }
    }

    private func otherRegularApplications() -> [NSRunningApplication] {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        return NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && $0.processIdentifier != ownPID && !$0.isTerminated
        }
    }

    // MARK: Minimize all

    private func toggleMinimizeAll() {
        guard !isWorking else {
            return
        }
        isWorking = true

        let toRestore = minimizedByUs
        minimizedByUs = []
        let applications = otherRegularApplications()

        // AX calls go to other apps and can be slow (an app that never answers costs the
        // full AX timeout), so do the work off the main thread, one task per app.
        workQueue.async { [weak self] in
            var minimized: [MinimizedWindow] = []

            if toRestore.contains(where: { DesktopActions.isMinimized($0.element) }) {
                for window in toRestore where DesktopActions.isMinimized(window.element) {
                    _ = AXUIElementSetAttributeValue(window.element, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
                }
            } else {
                let lock = NSLock()
                DispatchQueue.concurrentPerform(iterations: applications.count) { index in
                    let application = applications[index]
                    for window in DesktopActions.standardWindows(of: application) where !DesktopActions.isMinimized(window) {
                        if AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanTrue) == .success {
                            lock.lock()
                            minimized.append(MinimizedWindow(pid: application.processIdentifier, element: window))
                            lock.unlock()
                        }
                    }
                }
            }

            DispatchQueue.main.async {
                self?.minimizedByUs = minimized
                self?.isWorking = false
            }
        }
    }

    private static func standardWindows(of application: NSRunningApplication) -> [AXUIElement] {
        let appElement = AXUIElementCreateApplication(application.processIdentifier)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &value) == .success,
              let values = value as? [Any] else {
            return []
        }
        let windows = values.compactMap { item -> AXUIElement? in
            let cfValue = item as CFTypeRef
            guard CFGetTypeID(cfValue) == AXUIElementGetTypeID() else {
                return nil
            }
            return unsafeBitCast(cfValue, to: AXUIElement.self)
        }
        return windows.filter { window in
            var subrole: CFTypeRef?
            guard AXUIElementCopyAttributeValue(window, kAXSubroleAttribute as CFString, &subrole) == .success,
                  let subroleString = subrole as? String else {
                return false
            }
            return subroleString == (kAXStandardWindowSubrole as String)
        }
    }

    private static func isMinimized(_ window: AXUIElement) -> Bool {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, kAXMinimizedAttribute as CFString, &value) == .success else {
            return false
        }
        return (value as? Bool) ?? false
    }

    // MARK: Hide apps

    private func toggleHide(keepingFrontmost: Bool) {
        let stillHidden = hiddenByUs.filter { !$0.isTerminated && $0.isHidden }
        if !stillHidden.isEmpty {
            stillHidden.forEach { $0.unhide() }
            hiddenByUs = []
            return
        }

        let frontmostPID = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let targets = otherRegularApplications().filter { application in
            !application.isHidden && !(keepingFrontmost && application.processIdentifier == frontmostPID)
        }
        targets.forEach { $0.hide() }
        hiddenByUs = targets
    }

    // MARK: Mission Control

    /// Mission Control.app: no argument opens Mission Control, "1" toggles Show Desktop.
    private func openMissionControl(arguments: [String]) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.exposelauncher") else {
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.arguments = arguments
        NSWorkspace.shared.openApplication(at: url, configuration: configuration)
    }
}
