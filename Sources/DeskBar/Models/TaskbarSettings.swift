import AppKit
import Combine

enum DockMode: String, CaseIterable {
    case independent
    case autoHide
    case hidden
}

enum WindowGroupingMode: String, CaseIterable {
    case never
    case automatic
    case always
}

enum DeskBarLayoutMode: String, CaseIterable {
    case fullWidth
    case fullWidthGlass
    case compact
    case compactGlass
}

/// WinDock: overall look of the taskbar.
enum TaskbarThemeStyle: String, CaseIterable {
    /// Frosted, translucent and light like the Catalina Dock (follows Light/Dark mode).
    case lightGlass
    /// Opaque grey gradient like a macOS window title bar, with light toolbar-style buttons.
    case macOSGray
    /// The original DeskBar look: dark translucent glass.
    case darkGlass
    /// Mac OS X Tiger: brushed aluminium with an Aqua-blue active window.
    case brushedMetal
    /// BeOS / Haiku: light grey with the yellow tab as the active window.
    case yellowTab
    /// Windows 7: blue-tinted glass with a glossy top half.
    case aeroGlass
    /// iMac G3 (1998): translucent teal plastic with ribs, white pinstripe pills, a candy-gel
    /// active window.
    case bondiBlue
    /// The same iMac plastic without colour: frosted, light and clear.
    case bondiCrystal
    /// Matte porcelain with teal accent, edge to edge, widgets in recessed trays.
    case porcelainFullA
    /// The same porcelain edge to edge, with raised keys and a teal line on top.
    case porcelainFullB
    /// Porcelain as a rounded bar floating above the bottom edge.
    case porcelainFree
}

/// WinDock: icon shown on the Start button (leftmost taskbar button).
enum StartButtonIcon: String, CaseIterable {
    case launchpad
    case fourSquares
    case dotGrid
    case appleLogo
    case custom
}

/// WinDock: icon of the desktop button at the far right of the taskbar.
enum DesktopButtonIcon: String, CaseIterable {
    case desktop        // a small monitor
    case stackedWindows // windows going down
    case cornerStrip    // thin vertical bar, as in Windows 10
    case appleLogo
}

/// WinDock: what the desktop button did before it got its own Shortcuts section. Kept to
/// migrate the old setting and as the action type of `DesktopActions`.
enum DesktopButtonAction: String, CaseIterable {
    case minimizeAll    // click again restores them
    case hideAllApps    // click again shows them
    case hideOtherApps  // everything except the frontmost app
    case showDesktop    // macOS "Show Desktop": windows slide aside
    case missionControl
}

/// WinDock: what the Start button opens.
enum StartButtonAction: String, CaseIterable {
    case launchpad
    case applicationsMenu
    case applicationsFolder
    case spotlight
    case missionControl
    case showDesktop
    case homeFolder
    case systemPreferences
}

/// WinDock: where a mouse shortcut applies.
enum ClickTarget: String, CaseIterable {
    case windowButton
    case emptyArea
    case startButton
    case trayIcon        // the icons of the app tray
    case desktopButton
}

enum ClickButton: String, CaseIterable {
    case left
    case middle
    case right
    case doubleClick   // empty taskbar area only
}

/// WinDock: what a mouse shortcut does. `defaultBehavior` keeps DeskBar's built-in behaviour.
enum TaskbarClickAction: String, CaseIterable {
    case defaultBehavior
    case nothing
    // Window button only
    case activateOrMinimize
    case activateOrHide       // like activateOrMinimize, but hides the app instantly (Cmd-H)
    case showDownloads        // Downloads menu (recent downloads)
    case maximizeOrRestore
    case closeWindow
    case minimizeWindow
    case hideApp
    case quitApp
    case hideFromTray         // app tray icons: remove this app's icon from the tray
    case newWindow
    case appExpose
    case windowMenu
    // Anywhere
    case startButtonAction
    case applicationsMenu
    case launchpad
    case spotlight
    case missionControl
    case minimizeAllWindows
    case hideAllApps
    case hideOtherApps
    case showDesktop
    case toggleDesktopIcons   // hide or show the icons on the desktop (Finder)
    case lockScreen
    case logOut
    case sleep
    case restart
    case shutDown
    case systemPreferences
    case terminal
    case openSettings
}

/// WinDock: taskbar clock.
enum ClockTimeFormat: String, CaseIterable {
    case hour24
    case hour12
}

enum ClockFont: String, CaseIterable {
    case system
    case systemMonospacedDigits
    case helveticaNeue
    case avenirNext
    case futura
    case menlo
    case georgia
    case courier
}

enum ClockDateFormat: String, CaseIterable {
    case isoDate        // 2026-12-18
    case dayMonthYear   // 18/12/2026
    case monthDayYear   // 12/18/2026
    case shortMonth     // 18 dec. 2026 (localized)
    case weekdayShort   // fre 18 dec (localized)
    case weekdayLong    // fredag 18 december (localized)
}

enum SystemResourceWidgetLocation: String, CaseIterable {
    case taskbar
    case menuBar
}

/// WinDock: what appears when the pointer rests on a window button (Settings > Hover).
enum HoverContent: String, CaseIterable {
    case livePreview
    case previewWithButtons
    case infoCard
    case titleOnly

    var title: String {
        switch self {
        case .livePreview: return "Live preview"
        case .previewWithButtons: return "Live preview with close and minimize buttons"
        case .infoCard: return "Info card (icon, full title, CPU and memory)"
        case .titleOnly: return "Full title only"
        }
    }

    var showsImage: Bool {
        self == .livePreview || self == .previewWithButtons
    }
}

/// WinDock: how window buttons are drawn (Settings > Appearance > Window buttons).
enum TaskButtonStyle: String, CaseIterable {
    case rounded        // rounded tile with a thin outline (the original look)
    case roundedFlat    // rounded tile, no outline
    case straightFlat   // square tile, no outline, the full height of the taskbar

    var title: String {
        switch self {
        case .rounded: return "Rounded"
        case .roundedFlat: return "Rounded Flat"
        case .straightFlat: return "Straight Flat"
        }
    }
}

/// WinDock: one-click sizes for Settings > Appearance. Each sets the taskbar height, icon,
/// title and clock font sizes, the widest window button and the thumbnail size.
enum TaskbarSizePreset: Int, CaseIterable {
    case small
    case medium
    case large

    var title: String {
        switch self {
        case .small: return "Small"
        case .medium: return "Medium"
        case .large: return "Large"
        }
    }

    var taskbarHeight: CGFloat {
        switch self {
        case .small: return 32
        case .medium: return 40
        case .large: return 46
        }
    }

    var iconSize: CGFloat {
        switch self {
        case .small: return 16
        case .medium: return 24
        case .large: return 32
        }
    }

    var titleFontSize: CGFloat {
        switch self {
        case .small: return 11
        case .medium: return 12
        case .large: return 13
        }
    }

    var clockFontSize: CGFloat {
        switch self {
        case .small: return 11
        case .medium: return 12
        case .large: return 13
        }
    }

    var maxTaskWidth: CGFloat {
        switch self {
        case .small: return 170
        case .medium: return 200
        case .large: return 220
        }
    }

    var thumbnailSize: CGFloat {
        switch self {
        case .small: return 170
        case .medium: return 200
        case .large: return 220
        }
    }
}

enum AppsLauncherShortcut: String, CaseIterable {
    case commandTap
    case controlOptionReturn
    case controlOptionSpace
    case optionSpace
}

class TaskbarSettings: ObservableObject {
    static let defaultTaskbarHeight: CGFloat = 40
    static let defaultTitleFontSize: CGFloat = 12
    static let defaultTaskIconSize: CGFloat = 24
    static let defaultMaxTaskWidth: CGFloat = 200
    static let defaultThumbnailSize: CGFloat = 200

    private let defaults: UserDefaults

    @Published var taskbarHeight: CGFloat {
        didSet {
            // WinDock: never lower than the window buttons (they grow with large icons).
            if taskbarHeight < TaskButtonView.iconContentHeight {
                taskbarHeight = TaskButtonView.iconContentHeight
            }
            TaskButtonView.taskbarHeight = taskbarHeight
            defaults.set(taskbarHeight, forKey: "taskbarHeight")
        }
    }

    /// WinDock: Rounded, Rounded Flat or Straight Flat window buttons.
    @Published var taskButtonStyle: TaskButtonStyle {
        didSet {
            TaskButtonView.fillsTaskbarHeight = taskButtonStyle == .straightFlat
            defaults.set(taskButtonStyle.rawValue, forKey: "windockTaskButtonStyle")
        }
    }

    /// WinDock: size of the app icon on window buttons (16-40 pt).
    @Published var taskIconSize: CGFloat {
        didSet {
            defaults.set(taskIconSize, forKey: "windockTaskIconSize")
            TaskButtonView.iconSize = taskIconSize
            // A larger icon makes the buttons taller; grow the taskbar if it no longer fits.
            if taskbarHeight < TaskButtonView.iconContentHeight {
                taskbarHeight = TaskButtonView.iconContentHeight
            }
        }
    }

    @Published var titleFontSize: CGFloat {
        didSet { defaults.set(titleFontSize, forKey: "titleFontSize") }
    }

    @Published var maxTaskWidth: CGFloat {
        didSet { defaults.set(maxTaskWidth, forKey: "maxTaskWidth") }
    }

    /// WinDock: all window buttons are `maxTaskWidth` wide while there is room, and shrink
    /// together, equally, when there is not.
    @Published var dynamicTaskResize: Bool {
        didSet { defaults.set(dynamicTaskResize, forKey: "windockDynamicTaskResize") }
    }

    @Published var showTitles: Bool {
        didSet { defaults.set(showTitles, forKey: "showTitles") }
    }

    @Published var groupingMode: WindowGroupingMode {
        didSet { defaults.set(groupingMode.rawValue, forKey: "groupingMode") }
    }

    @Published var dragReorder: Bool {
        didSet { defaults.set(dragReorder, forKey: "dragReorder") }
    }

    /// WinDock system tray. Sound: icon, click for volume slider / mute / output, scroll to change volume.
    @Published var showTrayVolume: Bool {
        didSet { defaults.set(showTrayVolume, forKey: "windockTrayVolume") }
    }

    /// WinDock system tray. Network: Wi-Fi strength or Ethernet; click to turn Wi-Fi on/off.
    @Published var showTrayNetwork: Bool {
        didSet { defaults.set(showTrayNetwork, forKey: "windockTrayNetwork") }
    }

    /// WinDock system tray. Bluetooth: on/off and paired devices (click to connect/disconnect).
    @Published var showTrayBluetooth: Bool {
        didSet { defaults.set(showTrayBluetooth, forKey: "windockTrayBluetooth") }
    }

    /// WinDock system tray. Battery level; only shown on Macs that have a battery.
    @Published var showTrayBattery: Bool {
        didSet { defaults.set(showTrayBattery, forKey: "windockTrayBattery") }
    }

    /// WinDock system tray. Keyboard input source (e.g. SV / EN); click to switch.
    @Published var showTrayInputSource: Bool {
        didSet { defaults.set(showTrayInputSource, forKey: "windockTrayInputSource") }
    }

    /// WinDock system tray. Eject button; only shown while a removable volume is mounted.
    @Published var showTrayEject: Bool {
        didSet { defaults.set(showTrayEject, forKey: "windockTrayEject") }
    }

    /// WinDock: Quick Folders in the launcher (Settings > Launcher), stored as JSON.
    @Published var quickFolders: [QuickFolder] {
        didSet {
            if let data = try? JSONEncoder().encode(quickFolders) {
                defaults.set(data, forKey: "windockQuickFolders")
            }
        }
    }

    /// WinDock: Downloads stack (recent downloads menu) after the pinned apps.
    @Published var showDownloadsStack: Bool {
        didSet { defaults.set(showDownloadsStack, forKey: "windockShowDownloadsStack") }
    }

    /// WinDock: thin separator lines next to the Start button and the tray. Hidden by default.
    @Published var showZoneSeparators: Bool {
        didSet { defaults.set(showZoneSeparators, forKey: "windockShowZoneSeparators") }
    }

    @Published var thumbnailSize: CGFloat {
        didSet { defaults.set(thumbnailSize, forKey: "thumbnailSize") }
    }

    @Published var hoverDelay: TimeInterval {
        didSet {
            defaults.set(hoverDelay, forKey: "hoverDelay")
            Self.applyToolTipDelay(showsNames: hoverShowsNames, delay: hoverDelay)
        }
    }

    // MARK: WinDock: Hover (Settings > Hover)

    /// Delays offered in Settings > Hover (seconds; 0 = instant).
    static let hoverDelayChoices: [TimeInterval] = [0, 0.25, 0.5, 0.75, 1, 1.5, 2]

    /// Master switch: show anything at all when resting on a window button.
    @Published var hoverEnabled: Bool {
        didSet { defaults.set(hoverEnabled, forKey: "windockHoverEnabled") }
    }

    @Published var hoverContent: HoverContent {
        didSet { defaults.set(hoverContent.rawValue, forKey: "windockHoverContent") }
    }

    /// Fade the hover window in (true) or show it at once (false).
    @Published var hoverFades: Bool {
        didSet { defaults.set(hoverFades, forKey: "windockHoverFades") }
    }

    /// Show every window of the app side by side, not only the hovered one.
    @Published var hoverShowsAllWindows: Bool {
        didSet { defaults.set(hoverShowsAllWindows, forKey: "windockHoverShowsAllWindows") }
    }

    /// Experimental: resting on a preview shows that window in place over a dimmed screen.
    @Published var hoverPeek: Bool {
        didSet { defaults.set(hoverPeek, forKey: "windockHoverPeek") }
    }

    /// Previous / play-pause / next under Music and Spotify.
    @Published var hoverMediaControls: Bool {
        didSet { defaults.set(hoverMediaControls, forKey: "windockHoverMediaControls") }
    }

    /// Window buttons light up under the pointer.
    @Published var hoverHighlight: Bool {
        didSet { defaults.set(hoverHighlight, forKey: "windockHoverHighlight") }
    }

    /// Names (tooltips) for the launcher, tray icons, clock and other taskbar items.
    @Published var hoverShowsNames: Bool {
        didSet {
            defaults.set(hoverShowsNames, forKey: "windockHoverShowsNames")
            Self.applyToolTipDelay(showsNames: hoverShowsNames, delay: hoverDelay)
        }
    }

    /// Tooltips follow the hover delay; turning names off pushes them out of reach.
    static func applyToolTipDelay(showsNames: Bool, delay: TimeInterval) {
        let milliseconds = showsNames ? max(50, Int(delay * 1000)) : 100_000_000
        UserDefaults.standard.set(milliseconds, forKey: "NSInitialToolTipDelay")
    }

    /// App-level tray icons only; window buttons and minimized-window items remain available.
    @Published private(set) var hiddenTrayApps: [String: String] {
        didSet { defaults.set(hiddenTrayApps, forKey: "hiddenTrayApps") }
    }

    /// Shows the app tray (icons of running apps without windows) in the taskbar.
    @Published var showAppTray: Bool {
        didSet { defaults.set(showAppTray, forKey: "windockShowAppTray") }
    }

    @Published var enableTrayIconHiding: Bool {
        didSet { defaults.set(enableTrayIconHiding, forKey: "enableTrayIconHiding") }
    }

    /// WinDock: hide the macOS menu bar automatically while DeskBar runs.
    @Published var autoHideMenuBar: Bool {
        didSet { defaults.set(autoHideMenuBar, forKey: "windockAutoHideMenuBar") }
    }

    @Published var dockMode: DockMode {
        didSet { defaults.set(dockMode.rawValue, forKey: "dockMode") }
    }

    @Published var showOverFullScreenApps: Bool {
        didSet { defaults.set(showOverFullScreenApps, forKey: "showOverFullScreenApps") }
    }

    @Published var flashAttentionIndicators: Bool {
        didSet { defaults.set(flashAttentionIndicators, forKey: "flashAttentionIndicators") }
    }

    @Published var showProgressIndicators: Bool {
        didSet { defaults.set(showProgressIndicators, forKey: "showProgressIndicators") }
    }

    @Published var enableActivityMode: Bool {
        didSet { defaults.set(enableActivityMode, forKey: "enableActivityMode") }
    }

    @Published var showSystemResourceWidget: Bool {
        didSet { defaults.set(showSystemResourceWidget, forKey: "showSystemResourceWidget") }
    }

    @Published var showSystemResourceMemoryMetric: Bool {
        didSet { defaults.set(showSystemResourceMemoryMetric, forKey: "showSystemResourceMemoryMetric") }
    }

    @Published var showSystemResourceCPUMetric: Bool {
        didSet { defaults.set(showSystemResourceCPUMetric, forKey: "showSystemResourceCPUMetric") }
    }

    @Published var showSystemResourceGPUMetric: Bool {
        didSet { defaults.set(showSystemResourceGPUMetric, forKey: "showSystemResourceGPUMetric") }
    }

    @Published var showSystemResourceNetworkMetric: Bool {
        didSet { defaults.set(showSystemResourceNetworkMetric, forKey: "showSystemResourceNetworkMetric") }
    }

    @Published var systemResourceWidgetLocation: SystemResourceWidgetLocation {
        didSet { defaults.set(systemResourceWidgetLocation.rawValue, forKey: "systemResourceWidgetLocation") }
    }

    @Published var systemResourceWidgetCollapsed: Bool {
        didSet { defaults.set(systemResourceWidgetCollapsed, forKey: "systemResourceWidgetCollapsed") }
    }

    /// Fold the widget in again after one of its buttons was used.
    @Published var systemResourceWidgetCollapseAfterUse: Bool {
        didSet { defaults.set(systemResourceWidgetCollapseAfterUse, forKey: "windockSystemResourceCollapseAfterUse") }
    }

    @Published var systemResourceWidgetPinnedDisplayID: CGDirectDisplayID? {
        didSet {
            if let systemResourceWidgetPinnedDisplayID = systemResourceWidgetPinnedDisplayID {
                defaults.set(Int(systemResourceWidgetPinnedDisplayID), forKey: "systemResourceWidgetPinnedDisplayID")
            } else {
                defaults.removeObject(forKey: "systemResourceWidgetPinnedDisplayID")
            }
        }
    }

    @Published var showSessionManagerWidget: Bool {
        didSet { defaults.set(showSessionManagerWidget, forKey: "showSessionManagerWidget") }
    }

    @Published var sessionManagerWidgetPinnedDisplayID: CGDirectDisplayID? {
        didSet {
            if let sessionManagerWidgetPinnedDisplayID = sessionManagerWidgetPinnedDisplayID {
                defaults.set(Int(sessionManagerWidgetPinnedDisplayID), forKey: "sessionManagerWidgetPinnedDisplayID")
            } else {
                defaults.removeObject(forKey: "sessionManagerWidgetPinnedDisplayID")
            }
        }
    }

    @Published var startAtLogin: Bool {
        didSet { defaults.set(startAtLogin, forKey: "startAtLogin") }
    }

    @Published var showOnAllMonitors: Bool {
        didSet { defaults.set(showOnAllMonitors, forKey: "showOnAllMonitors") }
    }

    @Published var showClock: Bool {
        didSet { defaults.set(showClock, forKey: "windockShowClock") }
    }

    @Published var clockTimeFormat: ClockTimeFormat {
        didSet { defaults.set(clockTimeFormat.rawValue, forKey: "windockClockTimeFormat") }
    }

    @Published var clockFont: ClockFont {
        didSet { defaults.set(clockFont.rawValue, forKey: "windockClockFont") }
    }

    @Published var clockFontSize: CGFloat {
        didSet { defaults.set(Double(clockFontSize), forKey: "windockClockFontSize") }
    }

    @Published var clockShowDate: Bool {
        didSet { defaults.set(clockShowDate, forKey: "windockClockShowDate") }
    }

    @Published var clockDateFormat: ClockDateFormat {
        didSet { defaults.set(clockDateFormat.rawValue, forKey: "windockClockDateFormat") }
    }

    /// WinDock: mouse shortcuts, keyed "target.button" (e.g. "windowButton.middle").
    @Published var clickActions: [String: String] {
        didSet {
            defaults.set(clickActions, forKey: "windockClickActions")
            WindowManager.keepsHiddenWindowsInTaskZone = Self.usesHideAction(clickActions)
        }
    }

    /// WinDock: mouse shortcuts on first launch. Anything not listed is "Default".
    static let defaultClickActions: [String: String] = [
        ClickTarget.emptyArea.rawValue + "." + ClickButton.middle.rawValue: TaskbarClickAction.hideAllApps.rawValue,
        ClickTarget.emptyArea.rawValue + "." + ClickButton.doubleClick.rawValue: TaskbarClickAction.hideOtherApps.rawValue,
        ClickTarget.startButton.rawValue + "." + ClickButton.middle.rawValue: TaskbarClickAction.missionControl.rawValue,
        ClickTarget.startButton.rawValue + "." + ClickButton.right.rawValue: TaskbarClickAction.launchpad.rawValue,
        ClickTarget.desktopButton.rawValue + "." + ClickButton.left.rawValue: TaskbarClickAction.minimizeAllWindows.rawValue
    ]

    /// True when any window-button click is set to "Activate / hide". Windows of hidden apps
    /// then keep their (dimmed) button, so a click brings them back.
    static func usesHideAction(_ clickActions: [String: String]) -> Bool {
        clickActions.contains { key, value in
            key.hasPrefix(ClickTarget.windowButton.rawValue + ".") &&
                value == TaskbarClickAction.activateOrHide.rawValue
        }
    }

    func clickAction(_ target: ClickTarget, _ button: ClickButton) -> TaskbarClickAction {
        TaskbarClickAction(rawValue: clickActions["\(target.rawValue).\(button.rawValue)"] ?? "") ?? .defaultBehavior
    }

    func setClickAction(_ action: TaskbarClickAction, for target: ClickTarget, _ button: ClickButton) {
        clickActions["\(target.rawValue).\(button.rawValue)"] = action.rawValue
    }

    /// WinDock: the taskbar menu (right-click on a free spot). "Settings…" is always in it.
    @Published var taskbarMenuItems: [TaskbarMenuItem] {
        didSet { defaults.set(taskbarMenuItems.map { $0.dictionary }, forKey: "windockTaskbarMenuItems") }
    }

    @Published var showDesktopButton: Bool {
        didSet { defaults.set(showDesktopButton, forKey: "windockShowDesktopButton") }
    }

    @Published var desktopButtonIcon: DesktopButtonIcon {
        didSet { defaults.set(desktopButtonIcon.rawValue, forKey: "windockDesktopButtonIcon") }
    }

    @Published var showStartButton: Bool {
        didSet { defaults.set(showStartButton, forKey: "windockShowStartButton") }
    }

    @Published var startButtonIcon: StartButtonIcon {
        didSet { defaults.set(startButtonIcon.rawValue, forKey: "windockStartButtonIcon") }
    }

    /// Image file used when `startButtonIcon == .custom`.
    @Published var startButtonCustomIconPath: String? {
        didSet { defaults.set(startButtonCustomIconPath, forKey: "windockStartButtonCustomIconPath") }
    }

    @Published var startButtonAction: StartButtonAction {
        didSet { defaults.set(startButtonAction.rawValue, forKey: "windockStartButtonAction") }
    }

    @Published var themeStyle: TaskbarThemeStyle {
        didSet {
            defaults.set(themeStyle.rawValue, forKey: "windockThemeStyle")
            refreshAccent()
        }
    }

    /// Themes (raw values) that are set to use the macOS accent colour.
    @Published var accentThemes: Set<String> {
        didSet {
            defaults.set(Array(accentThemes).sorted(), forKey: "windockAccentThemes")
            refreshAccent()
        }
    }

    /// Goes up when the accent colour is changed in System Preferences, so views redraw.
    @Published private(set) var accentRevision = 0

    /// True when the current theme can take the accent colour at all.
    var themeSupportsAccent: Bool {
        TaskbarTheme.supportsAccent(themeStyle)
    }

    /// True when the current theme takes it and it is switched on.
    var usesAccentColor: Bool {
        themeSupportsAccent && accentThemes.contains(themeStyle.rawValue)
    }

    func setUsesAccentColor(_ isOn: Bool) {
        guard themeSupportsAccent else {
            return
        }
        if isOn {
            accentThemes.insert(themeStyle.rawValue)
        } else {
            accentThemes.remove(themeStyle.rawValue)
        }
    }

    /// Fires when the theme, the accent setting or the macOS accent colour changes.
    var themeAppearanceChanges: AnyPublisher<Void, Never> {
        Publishers.Merge3(
            $themeStyle.map { _ in () },
            $accentThemes.map { _ in () },
            $accentRevision.map { _ in () }
        )
        .eraseToAnyPublisher()
    }

    private func refreshAccent() {
        TaskbarTheme.currentStyle = themeStyle
        TaskbarTheme.accentOverride = usesAccentColor ? NSColor.controlAccentColor : nil
    }

    @Published var layoutMode: DeskBarLayoutMode {
        didSet { defaults.set(layoutMode.rawValue, forKey: "layoutMode") }
    }

    @Published var enableWindowSwitcher: Bool {
        didSet { defaults.set(enableWindowSwitcher, forKey: "enableWindowSwitcher") }
    }

    @Published var enableBareCommandLauncher: Bool {
        didSet { defaults.set(enableBareCommandLauncher, forKey: "enableBareCommandLauncher") }
    }

    @Published var appsLauncherShortcut: AppsLauncherShortcut {
        didSet { defaults.set(appsLauncherShortcut.rawValue, forKey: "appsLauncherShortcut") }
    }

    @Published var enableSessionManagerPlugin: Bool {
        didSet { defaults.set(enableSessionManagerPlugin, forKey: "enableSessionManagerPlugin") }
    }

    @Published var showSessionManagerAgentTitles: Bool {
        didSet { defaults.set(showSessionManagerAgentTitles, forKey: "showSessionManagerAgentTitles") }
    }

    @Published var showSessionManagerActivityIndicators: Bool {
        didSet { defaults.set(showSessionManagerActivityIndicators, forKey: "showSessionManagerActivityIndicators") }
    }

    @Published var animateSessionManagerActivity: Bool {
        didSet { defaults.set(animateSessionManagerActivity, forKey: "animateSessionManagerActivity") }
    }

    @Published var enableSessionManagerTerminalActions: Bool {
        didSet { defaults.set(enableSessionManagerTerminalActions, forKey: "enableSessionManagerTerminalActions") }
    }

    @Published var showSessionManagerActionButton: Bool {
        didSet { defaults.set(showSessionManagerActionButton, forKey: "showSessionManagerActionButton") }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        taskbarHeight = defaults.object(forKey: "taskbarHeight") as? CGFloat ?? Self.defaultTaskbarHeight
        titleFontSize = defaults.object(forKey: "titleFontSize") as? CGFloat ?? Self.defaultTitleFontSize
        let storedTaskIconSize = min(40, max(16, defaults.object(forKey: "windockTaskIconSize") as? CGFloat ?? Self.defaultTaskIconSize))
        taskIconSize = storedTaskIconSize
        TaskButtonView.iconSize = storedTaskIconSize
        TaskButtonView.taskbarHeight = defaults.object(forKey: "taskbarHeight") as? CGFloat ?? Self.defaultTaskbarHeight
        let storedTaskButtonStyle = TaskButtonStyle(rawValue: defaults.string(forKey: "windockTaskButtonStyle") ?? "") ?? .rounded
        taskButtonStyle = storedTaskButtonStyle
        TaskButtonView.fillsTaskbarHeight = storedTaskButtonStyle == .straightFlat
        maxTaskWidth = defaults.object(forKey: "maxTaskWidth") as? CGFloat ?? Self.defaultMaxTaskWidth
        dynamicTaskResize = defaults.bool(forKey: "windockDynamicTaskResize")
        showTitles = defaults.object(forKey: "showTitles") as? Bool ?? true
        if let rawValue = defaults.string(forKey: "groupingMode"),
           let groupingMode = WindowGroupingMode(rawValue: rawValue) {
            self.groupingMode = groupingMode
        } else if defaults.object(forKey: "groupByApp") != nil {
            self.groupingMode = (defaults.object(forKey: "groupByApp") as? Bool ?? false) ? .always : .never
        } else {
            groupingMode = .never
        }
        dragReorder = defaults.object(forKey: "dragReorder") as? Bool ?? true
        showZoneSeparators = defaults.object(forKey: "windockShowZoneSeparators") as? Bool ?? false
        showDownloadsStack = defaults.object(forKey: "windockShowDownloadsStack") as? Bool ?? false
        if let data = defaults.data(forKey: "windockQuickFolders"),
           let stored = try? JSONDecoder().decode([QuickFolder].self, from: data) {
            quickFolders = stored
        } else {
            quickFolders = []
        }
        showTrayVolume = defaults.object(forKey: "windockTrayVolume") as? Bool ?? true
        showTrayNetwork = defaults.object(forKey: "windockTrayNetwork") as? Bool ?? true
        showTrayBluetooth = defaults.object(forKey: "windockTrayBluetooth") as? Bool ?? true
        showTrayBattery = defaults.object(forKey: "windockTrayBattery") as? Bool ?? true
        showTrayInputSource = defaults.object(forKey: "windockTrayInputSource") as? Bool ?? false
        showTrayEject = defaults.object(forKey: "windockTrayEject") as? Bool ?? true
        thumbnailSize = defaults.object(forKey: "thumbnailSize") as? CGFloat ?? Self.defaultThumbnailSize
        let storedHoverDelay = defaults.object(forKey: "hoverDelay") as? TimeInterval ?? 0.5
        hoverDelay = storedHoverDelay
        hoverEnabled = defaults.object(forKey: "windockHoverEnabled") as? Bool ?? true
        hoverContent = HoverContent(rawValue: defaults.string(forKey: "windockHoverContent") ?? "") ?? .previewWithButtons
        hoverFades = defaults.object(forKey: "windockHoverFades") as? Bool ?? true
        hoverShowsAllWindows = defaults.object(forKey: "windockHoverShowsAllWindows") as? Bool ?? false
        hoverPeek = defaults.object(forKey: "windockHoverPeek") as? Bool ?? false
        hoverMediaControls = defaults.object(forKey: "windockHoverMediaControls") as? Bool ?? true
        hoverHighlight = defaults.object(forKey: "windockHoverHighlight") as? Bool ?? true
        let storedShowsNames = defaults.object(forKey: "windockHoverShowsNames") as? Bool ?? true
        hoverShowsNames = storedShowsNames
        Self.applyToolTipDelay(showsNames: storedShowsNames, delay: storedHoverDelay)
        hiddenTrayApps = defaults.dictionary(forKey: "hiddenTrayApps") as? [String: String] ?? [:]
        enableTrayIconHiding = defaults.object(forKey: "enableTrayIconHiding") as? Bool ?? true
        showAppTray = defaults.object(forKey: "windockShowAppTray") as? Bool ?? true
        autoHideMenuBar = defaults.object(forKey: "windockAutoHideMenuBar") as? Bool ?? false
        dockMode = DockMode(rawValue: defaults.string(forKey: "dockMode") ?? "") ?? .independent
        showOverFullScreenApps = defaults.object(forKey: "showOverFullScreenApps") as? Bool ?? false
        flashAttentionIndicators = defaults.object(forKey: "flashAttentionIndicators") as? Bool ?? true
        showProgressIndicators = defaults.object(forKey: "showProgressIndicators") as? Bool ?? true
        enableActivityMode = defaults.object(forKey: "enableActivityMode") as? Bool ?? true
        showSystemResourceWidget = defaults.object(forKey: "showSystemResourceWidget") as? Bool ?? true
        showSystemResourceMemoryMetric = defaults.object(forKey: "showSystemResourceMemoryMetric") as? Bool ?? true
        showSystemResourceCPUMetric = defaults.object(forKey: "showSystemResourceCPUMetric") as? Bool ?? true
        showSystemResourceGPUMetric = defaults.object(forKey: "showSystemResourceGPUMetric") as? Bool ?? true
        showSystemResourceNetworkMetric = defaults.object(forKey: "showSystemResourceNetworkMetric") as? Bool ?? true
        systemResourceWidgetLocation = SystemResourceWidgetLocation(
            rawValue: defaults.string(forKey: "systemResourceWidgetLocation") ?? ""
        ) ?? .taskbar
        systemResourceWidgetCollapsed = defaults.object(forKey: "systemResourceWidgetCollapsed") as? Bool ?? true
        systemResourceWidgetCollapseAfterUse = defaults.object(forKey: "windockSystemResourceCollapseAfterUse") as? Bool ?? false
        if let pinnedDisplayID = defaults.object(forKey: "systemResourceWidgetPinnedDisplayID") as? NSNumber {
            systemResourceWidgetPinnedDisplayID = CGDirectDisplayID(pinnedDisplayID.uint32Value)
        } else {
            systemResourceWidgetPinnedDisplayID = nil
        }
        showSessionManagerWidget = defaults.object(forKey: "showSessionManagerWidget") as? Bool ?? true
        if let pinnedDisplayID = defaults.object(forKey: "sessionManagerWidgetPinnedDisplayID") as? NSNumber {
            sessionManagerWidgetPinnedDisplayID = CGDirectDisplayID(pinnedDisplayID.uint32Value)
        } else {
            sessionManagerWidgetPinnedDisplayID = nil
        }
        startAtLogin = defaults.object(forKey: "startAtLogin") as? Bool ?? false
        showOnAllMonitors = defaults.object(forKey: "showOnAllMonitors") as? Bool ?? true
        layoutMode = DeskBarLayoutMode(rawValue: defaults.string(forKey: "layoutMode") ?? "") ?? .fullWidth
        themeStyle = TaskbarThemeStyle(rawValue: defaults.string(forKey: "windockThemeStyle") ?? "") ?? .macOSGray
        accentThemes = Set(defaults.stringArray(forKey: "windockAccentThemes") ?? [])
        showStartButton = defaults.object(forKey: "windockShowStartButton") as? Bool ?? true
        taskbarMenuItems = TaskbarMenuItem.load(from: defaults.array(forKey: "windockTaskbarMenuItems") as? [[String: String]])
        showDesktopButton = defaults.object(forKey: "windockShowDesktopButton") as? Bool ?? true
        var storedClickActions = defaults.dictionary(forKey: "windockClickActions") as? [String: String]
            ?? Self.defaultClickActions
        // Migrate the old Behavior checkbox "Clicking the active window hides it".
        let leftClickKey = ClickTarget.windowButton.rawValue + "." + ClickButton.left.rawValue
        if defaults.object(forKey: "windockActiveClickHidesApp") as? Bool == true,
           storedClickActions[leftClickKey] == nil {
            storedClickActions[leftClickKey] = TaskbarClickAction.activateOrHide.rawValue
            defaults.set(storedClickActions, forKey: "windockClickActions")
        }
        defaults.removeObject(forKey: "windockActiveClickHidesApp")
        // The desktop button's click used to be its own setting; it is now a shortcut.
        let desktopLeftKey = ClickTarget.desktopButton.rawValue + "." + ClickButton.left.rawValue
        if storedClickActions[desktopLeftKey] == nil {
            let oldAction = DesktopButtonAction(rawValue: defaults.string(forKey: "windockDesktopButtonAction") ?? "") ?? .minimizeAll
            let migrated: TaskbarClickAction
            switch oldAction {
            case .minimizeAll: migrated = .minimizeAllWindows
            case .hideAllApps: migrated = .hideAllApps
            case .hideOtherApps: migrated = .hideOtherApps
            case .showDesktop: migrated = .showDesktop
            case .missionControl: migrated = .missionControl
            }
            storedClickActions[desktopLeftKey] = migrated.rawValue
            defaults.set(storedClickActions, forKey: "windockClickActions")
        }
        defaults.removeObject(forKey: "windockDesktopButtonAction")
        clickActions = storedClickActions
        // didSet does not run during init.
        WindowManager.keepsHiddenWindowsInTaskZone = Self.usesHideAction(storedClickActions)
        desktopButtonIcon = DesktopButtonIcon(rawValue: defaults.string(forKey: "windockDesktopButtonIcon") ?? "") ?? .desktop
        showClock = defaults.object(forKey: "windockShowClock") as? Bool ?? true
        clockTimeFormat = ClockTimeFormat(rawValue: defaults.string(forKey: "windockClockTimeFormat") ?? "") ?? .hour24
        clockFont = ClockFont(rawValue: defaults.string(forKey: "windockClockFont") ?? "") ?? .system
        clockFontSize = CGFloat(defaults.object(forKey: "windockClockFontSize") as? Double ?? 12)
        clockShowDate = defaults.object(forKey: "windockClockShowDate") as? Bool ?? false
        clockDateFormat = ClockDateFormat(rawValue: defaults.string(forKey: "windockClockDateFormat") ?? "") ?? .isoDate
        startButtonIcon = StartButtonIcon(rawValue: defaults.string(forKey: "windockStartButtonIcon") ?? "") ?? .appleLogo
        startButtonCustomIconPath = defaults.string(forKey: "windockStartButtonCustomIconPath")
        startButtonAction = StartButtonAction(rawValue: defaults.string(forKey: "windockStartButtonAction") ?? "") ?? .applicationsMenu
        enableWindowSwitcher = defaults.object(forKey: "enableWindowSwitcher") as? Bool ?? false
        enableBareCommandLauncher = defaults.object(forKey: "enableBareCommandLauncher") as? Bool ?? false
        appsLauncherShortcut = AppsLauncherShortcut(rawValue: defaults.string(forKey: "appsLauncherShortcut") ?? "") ?? .controlOptionReturn
        enableSessionManagerPlugin = false // WinDock: SM plugin removed
        showSessionManagerAgentTitles = defaults.object(forKey: "showSessionManagerAgentTitles") as? Bool ?? true
        showSessionManagerActivityIndicators = defaults.object(forKey: "showSessionManagerActivityIndicators") as? Bool ?? true
        animateSessionManagerActivity = defaults.object(forKey: "animateSessionManagerActivity") as? Bool ?? false
        enableSessionManagerTerminalActions = defaults.object(forKey: "enableSessionManagerTerminalActions") as? Bool ?? true
        showSessionManagerActionButton = defaults.object(forKey: "showSessionManagerActionButton") as? Bool ?? true

        refreshAccent()
        NotificationCenter.default.addObserver(
            forName: NSColor.systemColorsDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshAccent()
            self?.accentRevision += 1
        }
    }

    func hideTrayApp(bundleIdentifier: String, name: String) {
        guard !bundleIdentifier.isEmpty else { return }
        hiddenTrayApps[bundleIdentifier] = name
    }

    func showTrayApp(bundleIdentifier: String) {
        hiddenTrayApps.removeValue(forKey: bundleIdentifier)
    }

    func showAllTrayApps() {
        hiddenTrayApps.removeAll()
    }

    var hasEnabledSystemResourceMetric: Bool {
        showSystemResourceMemoryMetric ||
            showSystemResourceCPUMetric ||
            showSystemResourceGPUMetric ||
            showSystemResourceNetworkMetric
    }

    var showsSystemResourceWidgetInTaskbar: Bool {
        showSystemResourceWidget && systemResourceWidgetLocation == .taskbar
    }

    var showsSystemResourceWidgetInMenuBar: Bool {
        showSystemResourceWidget && systemResourceWidgetLocation == .menuBar && hasEnabledSystemResourceMetric
    }

    /// WinDock: applies Small / Medium / Large (Settings > Appearance > Size).
    func applySizePreset(_ preset: TaskbarSizePreset) {
        taskIconSize = preset.iconSize
        taskbarHeight = preset.taskbarHeight
        titleFontSize = preset.titleFontSize
        clockFontSize = preset.clockFontSize
        maxTaskWidth = preset.maxTaskWidth
        thumbnailSize = preset.thumbnailSize
    }

    /// The preset that matches the current sizes, or nil when they have been adjusted by hand.
    var currentSizePreset: TaskbarSizePreset? {
        TaskbarSizePreset.allCases.first { preset in
            taskIconSize == preset.iconSize
                && taskbarHeight == preset.taskbarHeight
                && titleFontSize == preset.titleFontSize
                && clockFontSize == preset.clockFontSize
                && maxTaskWidth == preset.maxTaskWidth
        }
    }

    func resetAppearanceSlidersToDefaults() {
        taskbarHeight = Self.defaultTaskbarHeight
        titleFontSize = Self.defaultTitleFontSize
        taskIconSize = Self.defaultTaskIconSize
        maxTaskWidth = Self.defaultMaxTaskWidth
        thumbnailSize = Self.defaultThumbnailSize
    }
}
