import AppKit
import ApplicationServices

final class TrayIconView: NSView {
    private let application: TrayApplicationInfo
    private let pinnedAppManager: PinnedAppManager
    private let accessibilityService: AccessibilityService
    private let hideFromTray: (() -> Void)?
    private let settings: TaskbarSettings?
    private let iconView = NSImageView()

    init(
        application: TrayApplicationInfo,
        pinnedAppManager: PinnedAppManager,
        accessibilityService: AccessibilityService = AccessibilityService(),
        hideFromTray: (() -> Void)? = nil,
        settings: TaskbarSettings? = nil
    ) {
        self.application = application
        self.pinnedAppManager = pinnedAppManager
        self.accessibilityService = accessibilityService
        self.hideFromTray = hideFromTray
        self.settings = settings
        super.init(frame: .zero)

        translatesAutoresizingMaskIntoConstraints = false
        toolTip = application.name
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(application.name)

        configureSubviews()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: 24, height: 24)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) {
            showContextMenu(with: event)
            return
        }

        performClickAction(settings?.clickAction(.trayIcon, .left) ?? .defaultBehavior, button: .left, event: event)
    }

    override func rightMouseDown(with event: NSEvent) {
        performClickAction(settings?.clickAction(.trayIcon, .right) ?? .defaultBehavior, button: .right, event: event)
    }

    override func otherMouseDown(with event: NSEvent) {
        guard event.buttonNumber == 2 else {
            super.otherMouseDown(with: event)
            return
        }
        performClickAction(settings?.clickAction(.trayIcon, .middle) ?? .defaultBehavior, button: .middle, event: event)
    }

    /// Settings > Shortcuts > App tray icon.
    private func performClickAction(_ action: TaskbarClickAction, button: ClickButton, event: NSEvent) {
        switch action {
        case .defaultBehavior:
            switch button {
            case .left, .doubleClick:
                IconClickFeedback.show(on: iconView)
                activateApplication()
            case .right:
                showContextMenu(with: event)
            case .middle:
                break
            }
        case .hideApp:
            application.runningApplication?.hide()
        case .quitApp:
            application.runningApplication?.terminate()
        case .hideFromTray:
            hideFromTray?()
        default:
            guard let settings = settings else {
                return
            }
            IconClickFeedback.show(on: iconView)
            TaskbarClickActions.performGlobal(action, settings: settings, from: self)
        }
    }

    private func configureSubviews() {
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.wantsLayer = true
        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.image = application.icon?.scaled(to: NSSize(width: 24, height: 24))

        addSubview(iconView)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 24),
            heightAnchor.constraint(equalToConstant: 24),
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor),
            iconView.trailingAnchor.constraint(equalTo: trailingAnchor),
            iconView.topAnchor.constraint(equalTo: topAnchor),
            iconView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    private func activateApplication() {
        switch TrayActivationPlanner.action(
            bundleIdentifier: application.bundleIdentifier,
            hasAnyWindows: hasAnyApplicationWindows()
        ) {
        case .activateApplication:
            activateOrReopenApplication(shouldReopen: false)
        case .reopenApplication:
            activateOrReopenApplication(shouldReopen: true)
        case .openFinderWindow:
            LauncherApplicationActivator.openFinderWindow()
        }
    }

    private func activateOrReopenApplication(shouldReopen: Bool) {
        guard let bundleIdentifier = application.bundleIdentifier else {
            application.runningApplication?.unhide()
            application.runningApplication?.activate(options: .activateAllWindows)
            return
        }

        if let runningApplication = application.runningApplication {
            LauncherApplicationActivator.activate(
                runningApplication,
                bundleIdentifier: bundleIdentifier,
                applicationURL: application.bundleURL,
                shouldReopen: shouldReopen
            )
        } else if shouldReopen {
            LauncherApplicationActivator.reopen(
                bundleIdentifier: bundleIdentifier,
                applicationURL: application.bundleURL
            )
        } else {
            LauncherApplicationActivator.launch(
                bundleIdentifier: bundleIdentifier,
                applicationURL: application.bundleURL
            )
        }
    }

    private func hasAnyApplicationWindows() -> Bool? {
        guard let runningApplication = application.runningApplication else {
            return nil
        }

        return LauncherApplicationActivator.hasApplicationWindows(
            for: runningApplication,
            accessibilityService: accessibilityService
        )
    }

    func makeContextMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        let quitItem = NSMenuItem(title: "Quit", action: #selector(quitApplication(_:)), keyEquivalent: "")
        quitItem.target = self
        quitItem.isEnabled = application.runningApplication != nil
        menu.addItem(quitItem)

        let hideItem = NSMenuItem(title: "Hide", action: #selector(hideApplication(_:)), keyEquivalent: "")
        hideItem.target = self
        hideItem.isEnabled = application.runningApplication != nil
        menu.addItem(hideItem)

        let hideFromTrayItem = NSMenuItem(title: "Hide from Tray", action: #selector(hideTrayIcon(_:)), keyEquivalent: "")
        hideFromTrayItem.target = self
        hideFromTrayItem.isEnabled = hideFromTray != nil
        menu.addItem(hideFromTrayItem)

        let pinItem = NSMenuItem(title: "Pin to Launcher", action: #selector(pinToLauncher(_:)), keyEquivalent: "")
        pinItem.target = self
        pinItem.isEnabled = application.bundleIdentifier != nil
        menu.addItem(pinItem)

        return menu
    }

    private func showContextMenu(with event: NSEvent) {
        NSMenu.popUpContextMenu(makeContextMenu(), with: event, for: self)
    }

    @objc
    private func quitApplication(_ sender: Any?) {
        application.runningApplication?.terminate()
    }

    @objc
    private func hideApplication(_ sender: Any?) {
        application.runningApplication?.hide()
    }

    @objc
    private func hideTrayIcon(_ sender: Any?) {
        hideFromTray?()
    }

    @objc
    private func pinToLauncher(_ sender: Any?) {
        guard let bundleIdentifier = application.bundleIdentifier else {
            return
        }

        pinnedAppManager.pin(
            bundleIdentifier: bundleIdentifier,
            name: application.name
        )
    }
}
