import AppKit
import ApplicationServices

/// WinDock: mouse shortcuts (Settings > Shortcuts). Window-specific actions are run by
/// TaskButtonView; the rest run here.
enum TaskbarClickActions {
    /// Opens DeskBar Settings; set by the taskbar content view.
    static var openSettingsHandler: (() -> Void)?

    /// Set by TaskButtonView for the duration of an "Activate / hide" click, so the taskbar
    /// hides the active window's app instead of minimizing it.
    static var activationHidesActiveWindow = false

    // MARK: Which actions each target offers

    static let windowActions: [TaskbarClickAction] = [
        .defaultBehavior, .nothing,
        .activateOrMinimize, .activateOrHide, .maximizeOrRestore, .closeWindow, .minimizeWindow,
        .hideApp, .quitApp, .newWindow, .appExpose, .windowMenu
    ]

    static let globalActions: [TaskbarClickAction] = [
        .startButtonAction, .applicationsMenu, .launchpad, .spotlight, .showDownloads, .missionControl,
        .minimizeAllWindows, .hideAllApps, .hideOtherApps, .showDesktop, .toggleDesktopIcons,
        .lockScreen, .logOut, .sleep, .restart, .shutDown, .systemPreferences, .terminal, .openSettings
    ]

    /// What can be added to the taskbar menu: the same list as in Shortcuts. "Settings…" is
    /// always in the menu already.
    static let menuActions: [TaskbarClickAction] = globalActions.filter { $0 != .openSettings }

    static func actions(for target: ClickTarget) -> [TaskbarClickAction] {
        switch target {
        case .windowButton:
            return windowActions + globalActions
        case .trayIcon:
            return [.defaultBehavior, .nothing, .hideApp, .quitApp, .hideFromTray] + globalActions
        case .emptyArea, .startButton, .desktopButton:
            return [.defaultBehavior, .nothing] + globalActions
        }
    }

    static func buttons(for target: ClickTarget) -> [ClickButton] {
        target == .emptyArea ? [.left, .middle, .right, .doubleClick] : [.left, .middle, .right]
    }

    // MARK: Names

    static func title(for button: ClickButton) -> String {
        switch button {
        case .left: return "Left click"
        case .middle: return "Middle click"
        case .right: return "Right click"
        case .doubleClick: return "Double-click"
        }
    }

    /// Small grey text in Settings > Shortcuts: which button this is and where it sits.
    static func locationHint(for target: ClickTarget) -> String {
        switch target {
        case .windowButton: return "One button for each open window, in the middle of the taskbar"
        case .emptyArea: return "The free space on the taskbar, between the buttons and the tray"
        case .startButton: return "The button at the far left of the taskbar"
        case .trayIcon: return "The small icons of apps without windows, left of the system tray"
        case .desktopButton: return "The thin button at the far right, after the clock"
        }
    }

    static func title(for target: ClickTarget) -> String {
        switch target {
        case .windowButton: return "Window button"
        case .emptyArea: return "Empty taskbar area"
        case .startButton: return "Start button"
        case .trayIcon: return "App tray icon"
        case .desktopButton: return "Desktop button"
        }
    }

    /// "Default" spells out what the built-in behaviour is for that target and button.
    static func title(for action: TaskbarClickAction, target: ClickTarget, button: ClickButton) -> String {
        guard action == .defaultBehavior else {
            return title(for: action)
        }
        switch (target, button) {
        case (.windowButton, .left): return "Default (activate / minimize)"
        case (.windowButton, .middle): return "Default (close window)"
        case (.windowButton, .right): return "Default (window menu)"
        case (.emptyArea, .right): return "Default (Taskbar menu)"
        case (.startButton, .left): return "Default (Start button action)"
        case (.startButton, .right): return "Default (Start button menu)"
        case (.trayIcon, .left): return "Default (open the app)"
        case (.trayIcon, .right): return "Default (menu: quit, hide, pin)"
        case (.desktopButton, .left): return "Default (minimize all windows)"
        case (.desktopButton, .right): return "Default (menu: settings, hide button)"
        default: return "Default (nothing)"
        }
    }

    static func title(for action: TaskbarClickAction) -> String {
        switch action {
        case .defaultBehavior: return "Default"
        case .nothing: return "Do nothing"
        case .activateOrMinimize: return "Activate / minimize window"
        case .activateOrHide: return "Activate / hide window (instant)"
        case .maximizeOrRestore: return "Maximize / restore window"
        case .closeWindow: return "Close window"
        case .minimizeWindow: return "Minimize window"
        case .hideApp: return "Hide app"
        case .quitApp: return "Quit app"
        case .hideFromTray: return "Hide this icon from the app tray"
        case .newWindow: return "New window in app"
        case .appExpose: return "Show all windows of app"
        case .windowMenu: return "Window menu"
        case .startButtonAction: return "Start button action"
        case .applicationsMenu: return "Applications menu"
        case .launchpad: return "Launchpad"
        case .spotlight: return "Spotlight search"
        case .showDownloads: return "Show Downloads"
        case .missionControl: return "Mission Control"
        case .minimizeAllWindows: return "Minimize all windows"
        case .hideAllApps: return "Hide all apps"
        case .hideOtherApps: return "Hide other apps"
        case .showDesktop: return "Show desktop"
        case .toggleDesktopIcons: return "Hide / show desktop icons"
        case .lockScreen: return "Lock screen"
        case .logOut: return "Log out"
        case .sleep: return "Sleep"
        case .restart: return "Restart"
        case .shutDown: return "Shut down"
        case .systemPreferences: return "System Preferences"
        case .terminal: return "Terminal"
        case .openSettings: return "Open DeskBar Settings"
        }
    }

    // MARK: Global actions

    /// Runs an action that does not need a window. Returns false for window-only actions.
    @discardableResult
    static func performGlobal(_ action: TaskbarClickAction, settings: TaskbarSettings, from view: NSView) -> Bool {
        switch action {
        case .startButtonAction:
            StartButton.perform(settings.startButtonAction, from: view)
        case .applicationsMenu:
            StartButton.perform(.applicationsMenu, from: view)
        case .launchpad:
            StartButton.perform(.launchpad, from: view)
        case .spotlight:
            StartButton.perform(.spotlight, from: view)
        case .showDownloads:
            DownloadsMenu.shared.showAtMouse(from: view)
        case .missionControl:
            DesktopActions.shared.perform(.missionControl)
        case .minimizeAllWindows:
            DesktopActions.shared.perform(.minimizeAll)
        case .hideAllApps:
            DesktopActions.shared.perform(.hideAllApps)
        case .hideOtherApps:
            DesktopActions.shared.perform(.hideOtherApps)
        case .showDesktop:
            DesktopActions.shared.perform(.showDesktop)
        case .toggleDesktopIcons:
            DesktopIcons.toggle()
        case .lockScreen:
            // Control-Command-Q, the system "Lock Screen" shortcut.
            postKey(12, flags: [.maskControl, .maskCommand])
        case .logOut, .sleep, .restart, .shutDown:
            PowerActions.perform(action)
        case .systemPreferences:
            openApplication(bundleIdentifier: "com.apple.systempreferences")
        case .terminal:
            openApplication(bundleIdentifier: "com.apple.Terminal")
        case .openSettings:
            openSettingsHandler?()
        case .nothing:
            break
        default:
            return false
        }
        return true
    }

    /// Opens (or brings to the front) an app by bundle identifier.
    static func openApplication(bundleIdentifier: String) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) else {
            NSSound.beep()
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: configuration)
    }

    static func postKey(_ keyCode: CGKeyCode, flags: CGEventFlags) {
        let source = CGEventSource(stateID: .hidSystemState)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true)
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
        keyDown?.flags = flags
        keyUp?.flags = flags
        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)
    }

    /// Mission Control.app with argument "2" shows the frontmost app's windows (App Exposé).
    static func showApplicationWindows(of application: NSRunningApplication) {
        application.activate(options: [.activateIgnoringOtherApps])
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.exposelauncher") else {
                return
            }
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.arguments = ["2"]
            NSWorkspace.shared.openApplication(at: url, configuration: configuration)
        }
    }

    /// Activates the app and presses Command-N.
    static func openNewWindow(in application: NSRunningApplication) {
        application.activate(options: [.activateIgnoringOtherApps])
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            TaskbarClickActions.postKey(45, flags: .maskCommand)   // 45 = N
        }
    }
}

/// WinDock: Windows-style maximize/restore. Maximize fills the screen's visible area above
/// the taskbar; doing it again on a maximized window restores its previous frame.
enum WindowZoom {
    private static var savedFrames: [CGWindowID: CGRect] = [:]

    static func toggle(element: AXUIElement, windowID: CGWindowID, taskbarHeight: CGFloat) {
        guard let current = frame(of: element),
              let primaryScreen = NSScreen.screens.first else {
            return
        }

        // AX uses top-left origin on the primary screen; Cocoa uses bottom-left.
        let primaryHeight = primaryScreen.frame.height
        let center = NSPoint(x: current.midX, y: primaryHeight - current.midY)
        let screen = NSScreen.screens.first { $0.frame.contains(center) } ?? primaryScreen
        let visible = screen.visibleFrame
        let bottom = max(visible.minY, screen.frame.minY + taskbarHeight + TaskbarTheme.floatingGap(for: TaskbarTheme.currentStyle))
        let target = CGRect(
            x: visible.minX,
            y: primaryHeight - visible.maxY,
            width: visible.width,
            height: visible.maxY - bottom
        )

        if let saved = savedFrames[windowID], isClose(current, target) {
            setFrame(saved, of: element)
            savedFrames[windowID] = nil
        } else {
            savedFrames[windowID] = current
            setFrame(target, of: element)
        }
    }

    private static func isClose(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) < 8 && abs(a.minY - b.minY) < 8 &&
            abs(a.width - b.width) < 8 && abs(a.height - b.height) < 8
    }

    private static func frame(of element: AXUIElement) -> CGRect? {
        var positionValue: CFTypeRef?
        var sizeValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &positionValue) == .success,
              AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sizeValue) == .success,
              let positionRef = positionValue,
              let sizeRef = sizeValue,
              CFGetTypeID(positionRef) == AXValueGetTypeID(),
              CFGetTypeID(sizeRef) == AXValueGetTypeID() else {
            return nil
        }
        var position = CGPoint.zero
        var size = CGSize.zero
        // swiftlint:disable:next force_cast
        AXValueGetValue(positionRef as! AXValue, .cgPoint, &position)
        // swiftlint:disable:next force_cast
        AXValueGetValue(sizeRef as! AXValue, .cgSize, &size)
        return CGRect(origin: position, size: size)
    }

    private static func setFrame(_ frame: CGRect, of element: AXUIElement) {
        var position = frame.origin
        var size = frame.size
        guard let positionValue = AXValueCreate(.cgPoint, &position),
              let sizeValue = AXValueCreate(.cgSize, &size) else {
            return
        }
        // Position, size, then position again: some apps clamp the size to the screen
        // edge they are currently on.
        _ = AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, positionValue)
        _ = AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, sizeValue)
        _ = AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, positionValue)
    }
}
