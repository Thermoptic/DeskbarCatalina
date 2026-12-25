import AppKit
import ApplicationServices
import Combine
import Darwin

final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let minimumTaskbarReservationHeight: CGFloat = 32

    private var panels: [CGDirectDisplayID: TaskbarPanel] = [:]
    private var contentViews: [CGDirectDisplayID: TaskbarContentView] = [:]
    private var windowManager: WindowManager?
    private var permissionsManager: PermissionsManager?
    private var settings: TaskbarSettings?
    private var dockManager: DockManager?
    private var blacklistManager: BlacklistManager?
    private var pinnedAppManager: PinnedAppManager?
    private var loginItemManager: LoginItemManager?
    private var badgeMonitor: BadgeMonitor?
    private var appStateMonitor: AppStateMonitor?
    private var smPluginService: SMPluginService?
    private var systemResourceMonitor: SystemResourceMonitor?
    private var systemResourceStatusItemController: SystemResourceStatusItemController?
    private var thumbnailService: ThumbnailService?
    private var windowLayoutSnapshotManager: WindowLayoutSnapshotManager?
    private var windowSwitcherService: WindowSwitcherService?
    private var settingsWindowController: SettingsWindowController?
    private var statusItem: NSStatusItem?
    private var restoreWindowsMenuItem: NSMenuItem?
    private let singleInstanceLock = SingleInstanceLock()
    private var cancellables = Set<AnyCancellable>()
    private var signalSources: [DispatchSourceSignal] = []
    private var isHandlingTerminationSignal = false
    private var screenObserver: NSObjectProtocol?
    private var workspaceObservers: [NSObjectProtocol] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard singleInstanceLock.acquire() else {
            print("DeskBar: another instance is already running; exiting duplicate.")
            NSApp.terminate(nil)
            return
        }

        // WinDock: cap every Accessibility call at 1 s (system default is about 6 s).
        // DeskBar talks to other apps over AX on the main thread; a busy app would
        // otherwise freeze the taskbar for seconds and queue up the user's clicks.
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 1.0)

        let settings = TaskbarSettings()
        self.settings = settings
        loginItemManager = LoginItemManager(settings: settings)

        let dockManager = DockManager()
        self.dockManager = dockManager

        let blacklistManager = BlacklistManager()
        self.blacklistManager = blacklistManager

        let permissions = PermissionsManager()
        permissionsManager = permissions

        let pinnedAppManager = PinnedAppManager()
        self.pinnedAppManager = pinnedAppManager

        let wm = WindowManager(
            blacklistManager: blacklistManager,
            pinnedAppManager: pinnedAppManager
        )
        wm.taskbarHeight = Self.taskbarReservationHeight(for: settings.taskbarHeight)
            + TaskbarTheme.floatingGap(for: settings.themeStyle)
        windowManager = wm

        let badgeMonitor = BadgeMonitor()
        self.badgeMonitor = badgeMonitor

        let appStateMonitor = AppStateMonitor()
        self.appStateMonitor = appStateMonitor

        // WinDock: the Session Manager plugin is not part of this build.
        self.smPluginService = nil

        let systemResourceMonitor = SystemResourceMonitor()
        self.systemResourceMonitor = systemResourceMonitor

        let thumbnailService = ThumbnailService()
        self.thumbnailService = thumbnailService

        let windowLayoutSnapshotManager = WindowLayoutSnapshotManager(windowManager: wm)
        self.windowLayoutSnapshotManager = windowLayoutSnapshotManager

        let windowSwitcherService = WindowSwitcherService(
            windowManager: wm,
            settings: settings,
            thumbnailService: thumbnailService
        )
        self.windowSwitcherService = windowSwitcherService

        configureObservers(
            windowManager: wm,
            permissionsManager: permissions,
            settings: settings
        )
        refreshPanelsForCurrentConfiguration()
        DispatchQueue.main.async { [weak self] in
            self?.refreshPanelsForCurrentConfiguration()
        }

        settingsWindowController = SettingsWindowController(
            settings: settings,
            blacklistManager: blacklistManager,
            pinnedAppManager: pinnedAppManager
        )
        configureStatusItem()
        systemResourceStatusItemController = SystemResourceStatusItemController(
            settings: settings,
            monitor: systemResourceMonitor
        )
        bindDockMode(settings: settings)
        bindMenuBar(settings: settings)
        configureSignalHandlers()
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let screenObserver = screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }

        let workspaceCenter = NSWorkspace.shared.notificationCenter
        workspaceObservers.forEach(workspaceCenter.removeObserver)
        dockManager?.restoreDockState()
        dockManager?.restoreMenuBarState()
        dockManager?.removeWatchdog()
    }

    @objc
    private func openSettings(_ sender: Any?) {
        settingsWindowController?.showWindow(sender)
        settingsWindowController?.window?.makeKeyAndOrderFront(sender)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc
    private func quitApplication(_ sender: Any?) {
        NSApp.terminate(nil)
    }

    @objc
    private func restoreWindowsFromLastSleep(_ sender: Any?) {
        windowLayoutSnapshotManager?.restoreLatestSnapshot(manual: true)
        updateRestoreWindowsMenuItem()
    }

    private func bindDockMode(settings: TaskbarSettings) {
        dockManager?.apply(mode: settings.dockMode)

        settings.$dockMode
            .dropFirst()
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] mode in
                self?.dockManager?.apply(mode: mode)
            }
            .store(in: &cancellables)
    }

    private func bindMenuBar(settings: TaskbarSettings) {
        dockManager?.applyMenuBar(autoHide: settings.autoHideMenuBar)

        settings.$autoHideMenuBar
            .dropFirst()
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] autoHide in
                self?.dockManager?.applyMenuBar(autoHide: autoHide)
            }
            .store(in: &cancellables)
    }

    private func configureSignalHandlers() {
        [SIGTERM, SIGINT].forEach { signalNumber in
            signal(signalNumber, SIG_IGN)

            let source = DispatchSource.makeSignalSource(signal: signalNumber, queue: .main)
            source.setEventHandler { [weak self] in
                guard let self = self else {
                    return
                }

                self.dockManager?.restoreDockState()
                self.dockManager?.restoreMenuBarState()

                guard !self.isHandlingTerminationSignal else {
                    return
                }

                self.isHandlingTerminationSignal = true
                NSApp.terminate(nil)
            }
            source.resume()
            signalSources.append(source)
        }
    }

    /// The DeskBar hexagon mark as an 18 pt template image (adapts to light/dark menu bar).
    private static func menuBarLogo() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { rect in
            let center = NSPoint(x: rect.midX, y: rect.midY)
            let radius: CGFloat = 7.4
            let points = [-90.0, -30.0, 30.0, 90.0, 150.0, 210.0].map { degrees -> NSPoint in
                let angle = CGFloat(degrees) * .pi / 180
                return NSPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
            }
            let path = NSBezierPath()
            path.move(to: points[0])
            for point in points.dropFirst() {
                path.line(to: point)
            }
            path.close()
            // centre line (top to bottom vertex) and half bar to the right edge
            path.move(to: points[0])
            path.line(to: points[3])
            path.move(to: center)
            path.line(to: NSPoint(x: points[1].x, y: center.y))
            path.lineWidth = 1.7
            path.lineJoinStyle = .miter
            NSColor.black.setStroke()
            path.stroke()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "DeskBar"
        return image
    }

    private func configureStatusItem() {
        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        if let button = statusItem.button {
            // WinDock: the app's own hexagon mark instead of a gear.
            button.image = Self.menuBarLogo()
            button.toolTip = "DeskBar"
        }

        let menu = NSMenu()
        let settingsItem = NSMenuItem(
            title: "Settings...",
            action: #selector(openSettings(_:)),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)
        menu.addItem(.separator())

        let restoreWindowsItem = NSMenuItem(
            title: "Restore Windows From Last Sleep",
            action: #selector(restoreWindowsFromLastSleep(_:)),
            keyEquivalent: ""
        )
        restoreWindowsItem.target = self
        menu.addItem(restoreWindowsItem)
        restoreWindowsMenuItem = restoreWindowsItem
        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit",
            action: #selector(quitApplication(_:)),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)
        menu.addItem(.separator())

        // WinDock: version, build date and credits.
        let aboutItem = NSMenuItem(
            title: "About DeskBar…",
            action: #selector(showAbout(_:)),
            keyEquivalent: ""
        )
        aboutItem.target = self
        menu.addItem(aboutItem)

        statusItem.menu = menu
        self.statusItem = statusItem
        updateRestoreWindowsMenuItem()
    }

    @objc
    private func showAbout(_ sender: Any?) {
        AboutWindowController.shared.show()
    }

    private func configureObservers(
        windowManager: WindowManager,
        permissionsManager: PermissionsManager,
        settings: TaskbarSettings
    ) {
        permissionsManager.$isAccessibilityGranted
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.handleAccessibilityPermissionChange()
                self?.updateRestoreWindowsMenuItem()
            }
            .store(in: &cancellables)

        windowLayoutSnapshotManager?.$hasRestorableSnapshot
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateRestoreWindowsMenuItem()
            }
            .store(in: &cancellables)

        settings.$showOnAllMonitors
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refreshPanelsForCurrentConfiguration()
            }
            .store(in: &cancellables)

        settings.$taskbarHeight
            .receive(on: RunLoop.main)
            .sink { [weak self, weak settings] height in
                self?.windowManager?.taskbarHeight = Self.taskbarReservationHeight(for: height)
                    + TaskbarTheme.floatingGap(for: settings?.themeStyle ?? .macOSGray)
            }
            .store(in: &cancellables)

        settings.$themeStyle
            .receive(on: RunLoop.main)
            .sink { [weak self, weak settings] style in
                guard let settings = settings else {
                    return
                }
                self?.windowManager?.taskbarHeight = Self.taskbarReservationHeight(for: settings.taskbarHeight)
                    + TaskbarTheme.floatingGap(for: style)
            }
            .store(in: &cancellables)

        settings.$showOverFullScreenApps
            .receive(on: RunLoop.main)
            .sink { [weak self] showOverFullScreenApps in
                guard let self = self else {
                    return
                }

                self.panels.values.forEach {
                    $0.updateCollectionBehavior(showOverFullScreenApps: showOverFullScreenApps)
                }
                self.updatePanelVisibility()
            }
            .store(in: &cancellables)

        windowManager.$windows
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updatePanelVisibility()
            }
            .store(in: &cancellables)

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshPanelsForCurrentConfiguration()
        }

        let workspaceCenter = NSWorkspace.shared.notificationCenter
        let workspaceNames: [Notification.Name] = [
            NSWorkspace.didActivateApplicationNotification,
            NSWorkspace.activeSpaceDidChangeNotification
        ]

        workspaceObservers = workspaceNames.map { name in
            workspaceCenter.addObserver(
                forName: name,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.updatePanelVisibility()
            }
        }
    }

    private func reconcilePanels() {
        guard
            let settings = settings,
            let windowManager = windowManager,
            let permissionsManager = permissionsManager,
            let badgeMonitor = badgeMonitor,
            let appStateMonitor = appStateMonitor,
            let systemResourceMonitor = systemResourceMonitor,
            let blacklistManager = blacklistManager,
            let pinnedAppManager = pinnedAppManager
        else {
            return
        }

        let targetScreens = screensToShow(showOnAllMonitors: settings.showOnAllMonitors)
        let targetIDs = Set(targetScreens.compactMap(ScreenGeometry.displayID(for:)))

        for screen in targetScreens {
            guard let displayID = ScreenGeometry.displayID(for: screen) else {
                continue
            }

            if let panel = panels[displayID] {
                panel.updateFrame(for: screen)
                continue
            }

            let contentView = TaskbarContentView(
                windowManager: windowManager,
                badgeMonitor: badgeMonitor,
                appStateMonitor: appStateMonitor,
                smPluginService: smPluginService,
                permissionsManager: permissionsManager,
                settings: settings,
                blacklistManager: blacklistManager,
                pinnedAppManager: pinnedAppManager,
                systemResourceMonitor: systemResourceMonitor,
                thumbnailService: thumbnailService,
                displayID: displayID,
                openSettingsHandler: { [weak self] in
                    self?.openSettings(nil)
                }
            )
            let panel = TaskbarPanel(
                permissionsManager: permissionsManager,
                settings: settings,
                screen: screen
            )
            panel.updateCollectionBehavior(showOverFullScreenApps: settings.showOverFullScreenApps)
            panel.setContentSubview(contentView)
            contentView.preferredWidthDidChange = { [weak panel] in
                panel?.requestLayoutUpdate(animated: false)
            }

            contentViews[displayID] = contentView
            panels[displayID] = panel
        }

        let staleDisplayIDs = Set(panels.keys).subtracting(targetIDs)
        for displayID in staleDisplayIDs {
            panels[displayID]?.orderOut(nil)
            panels.removeValue(forKey: displayID)
            contentViews.removeValue(forKey: displayID)
        }

        windowManager.activeDisplayIDs = Set(panels.keys)
    }

    private func refreshPanelsForCurrentConfiguration() {
        reconcilePanels()
        handleAccessibilityPermissionChange()
        updatePanelVisibility()
        windowLayoutSnapshotManager?.handleDisplayConfigurationChange()
    }

    private func updatePanelVisibility() {
        guard let settings = settings, let windowManager = windowManager else {
            return
        }

        if settings.showOverFullScreenApps {
            panels.values.forEach { $0.orderFront(nil) }
            return
        }

        for (displayID, panel) in panels {
            guard let screen = ScreenGeometry.screen(for: displayID) else {
                panel.orderOut(nil)
                continue
            }

            if windowManager.hasFullScreenWindow(on: screen) {
                panel.orderOut(nil)
            } else {
                panel.orderFront(nil)
            }
        }
    }

    private func handleAccessibilityPermissionChange() {
        contentViews.values.forEach { $0.handleAccessibilityPermissionChange() }
        panels.values.forEach { $0.updateForAccessibilityPermissionChange() }
        windowSwitcherService?.updateForAccessibilityPermissionChange(
            isGranted: permissionsManager?.isAccessibilityGranted ?? false
        )
    }

    private func updateRestoreWindowsMenuItem() {
        restoreWindowsMenuItem?.isEnabled =
            (windowLayoutSnapshotManager?.hasRestorableSnapshot ?? false) &&
            (permissionsManager?.isAccessibilityGranted ?? false)
    }

    private func screensToShow(showOnAllMonitors: Bool) -> [NSScreen] {
        if showOnAllMonitors {
            return NSScreen.screens
        }

        if let mainScreen = NSScreen.main {
            return [mainScreen]
        }

        return NSScreen.screens.prefix(1).map { $0 }
    }

    private static func taskbarReservationHeight(for height: CGFloat) -> CGFloat {
        max(height, minimumTaskbarReservationHeight)
    }
}
