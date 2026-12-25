import AppKit
import Combine

final class SettingsView: NSView {
    private struct AppEntry {
        let displayName: String
        let bundleIdentifier: String
        let icon: NSImage?
    }

    private enum LauncherColumn {
        static let icon = NSUserInterfaceItemIdentifier("icon")
        static let name = NSUserInterfaceItemIdentifier("name")
        static let bundleIdentifier = NSUserInterfaceItemIdentifier("bundleIdentifier")
        static let actions = NSUserInterfaceItemIdentifier("launcherActions")
    }

    private enum BlacklistColumn {
        static let app = NSUserInterfaceItemIdentifier("blacklistApp")
        static let bundleIdentifier = NSUserInterfaceItemIdentifier("blacklistBundleIdentifier")
    }

    private static let launcherPasteboardType = NSPasteboard.PasteboardType("com.deskbar.pinned-app-row")

    private let settings: TaskbarSettings
    private let pinnedAppManager: PinnedAppManager
    private let blacklistManager: BlacklistManager
    private let tabView = NSTabView()
    private let screenCapturePanel = ScreenCaptureSettingsPanel()
    private let quickCommandPanel = QuickCommandSettingsPanel()
    private let nowPlayingPanel = NowPlayingSettingsPanel()

    private let menuBarModePopupButton = NSPopUpButton()
    private let desktopIconsButton = NSButton(title: "Hide desktop icons", target: nil, action: nil)
    private let startAtLoginCheckbox = NSButton(checkboxWithTitle: "Start at login", target: nil, action: nil)
    private let dockModePopupButton = NSPopUpButton()

    private let taskbarHeightSlider = NSSlider(value: 40, minValue: 32, maxValue: 60, target: nil, action: nil)
    private let layoutModePopupButton = NSPopUpButton()
    private let themeStylePopupButton = NSPopUpButton()
    private let useAccentColorCheckbox = NSButton(checkboxWithTitle: "Use the macOS accent colour", target: nil, action: nil)
    private let taskButtonStylePopupButton = NSPopUpButton()
    // WinDock: Hover settings (in Appearance).
    private let hoverEnabledCheckbox = NSButton(checkboxWithTitle: "Show a window when the pointer rests on a window button", target: nil, action: nil)
    private let hoverDelayPopupButton = NSPopUpButton()
    private let hoverContentPopupButton = NSPopUpButton()
    private let hoverAnimationPopupButton = NSPopUpButton()
    private let hoverShowsAllWindowsCheckbox = NSButton(checkboxWithTitle: "Show all windows of the app side by side", target: nil, action: nil)
    private let hoverPeekCheckbox = NSButton(checkboxWithTitle: "Peek: rest on a preview to see the window in place (experimental)", target: nil, action: nil)
    private let hoverMediaControlsCheckbox = NSButton(checkboxWithTitle: "Media controls (previous, play/pause, next) for Music and Spotify", target: nil, action: nil)
    private let hoverHighlightCheckbox = NSButton(checkboxWithTitle: "Light up window buttons under the pointer", target: nil, action: nil)
    private let hoverShowsNamesCheckbox = NSButton(checkboxWithTitle: "Show names on the launcher, tray icons, clock and Start button", target: nil, action: nil)
    // WinDock: Start button tab.
    private let showStartButtonCheckbox = NSButton(checkboxWithTitle: "Show Start button", target: nil, action: nil)
    private let startButtonIconPopupButton = NSPopUpButton()
    private let chooseStartButtonImageButton = NSButton(title: "Choose Image…", target: nil, action: nil)
    private let startButtonActionPopupButton = NSPopUpButton()
    // WinDock: Shortcuts tab; popups keyed "target.button".
    private var shortcutPopupButtons: [String: NSPopUpButton] = [:]
    // WinDock: Desktop button section.
    private let showDesktopButtonCheckbox = NSButton(checkboxWithTitle: "Show desktop button (right of the clock)", target: nil, action: nil)
    private let desktopButtonIconPopupButton = NSPopUpButton()
    // WinDock: Clock tab.
    private let showClockCheckbox = NSButton(checkboxWithTitle: "Show clock", target: nil, action: nil)
    private let clockTimeFormatPopupButton = NSPopUpButton()
    private let clockFontPopupButton = NSPopUpButton()
    private let clockFontSizeSlider = NSSlider(value: 12, minValue: 9, maxValue: 20, target: nil, action: nil)
    private let clockShowDateCheckbox = NSButton(checkboxWithTitle: "Show date under the time", target: nil, action: nil)
    private let clockDateFormatPopupButton = NSPopUpButton()
    /// WinDock: popup order of the themes.
    private let themeStyleOptions: [(TaskbarThemeStyle, String)] = [
        (.lightGlass, "Light Glass"),
        (.macOSGray, "macOS Grey"),
        (.darkGlass, "Dark Glass"),
        (.brushedMetal, "Brushed Metal"),
        (.yellowTab, "Yellow Tab"),
        (.aeroGlass, "Aero Glass"),
        (.bondiBlue, "Bondi Blue"),
        (.bondiCrystal, "Bondi Crystal"),
        (.porcelainFullA, "Porcelain Full A"),
        (.porcelainFullB, "Porcelain Full B"),
        (.porcelainFree, "Porcelain Free")
    ]
    private let titleFontSizeSlider = NSSlider(value: 12, minValue: 8, maxValue: 18, target: nil, action: nil)
    private let taskIconSizeSlider = NSSlider(value: 24, minValue: 16, maxValue: 40, target: nil, action: nil)
    private let maxTaskWidthSlider = NSSlider(value: 200, minValue: 100, maxValue: 400, target: nil, action: nil)
    private let dynamicTaskResizeCheckbox = NSButton(checkboxWithTitle: "Dynamic Resize", target: nil, action: nil)
    private let showTitlesCheckbox = NSButton(checkboxWithTitle: "Show titles", target: nil, action: nil)
    private let thumbnailSizeSlider = NSSlider(value: 200, minValue: 100, maxValue: 400, target: nil, action: nil)
    private let resetAppearanceSlidersButton = NSButton(title: "Reset Sliders to Defaults", target: nil, action: nil)

    private let hoverDelaySlider = NSSlider(value: 400, minValue: 100, maxValue: 1000, target: nil, action: nil)
    private let enableTrayIconHidingCheckbox = NSButton(checkboxWithTitle: "Hide the apps that are unticked in the list", target: nil, action: nil)
    private let showAppTrayCheckbox = NSButton(checkboxWithTitle: "Show the app tray in the taskbar", target: nil, action: nil)
    private lazy var appTrayListView: AppTrayAppListView = AppTrayAppListView(settings: settings)
    private let showAllHiddenTrayAppsButton = NSButton(title: "Show All Hidden Apps", target: nil, action: nil)
    private let groupingModePopupButton = NSPopUpButton()
    private let dragReorderCheckbox = NSButton(checkboxWithTitle: "Drag reorder", target: nil, action: nil)
    /// WinDock: Small / Medium / Large size presets (Appearance).
    private let sizePresetControl = NSSegmentedControl(
        labels: TaskbarSizePreset.allCases.map { $0.title },
        trackingMode: .selectOne,
        target: nil,
        action: nil
    )
    /// WinDock: shortcut for Settings > Shortcuts > Window button > Left click.
    private let activeClickModeControl = NSSegmentedControl(
        labels: ["Minimize", "Hide (instant)"],
        trackingMode: .selectOne,
        target: nil,
        action: nil
    )
    /// WinDock: Settings > Widgets > System tray. One checkbox per tray item.
    private lazy var systemTrayOptions: [(checkbox: NSButton, keyPath: ReferenceWritableKeyPath<TaskbarSettings, Bool>)] = [
        (NSButton(checkboxWithTitle: "Volume (click for slider and output, scroll to change)", target: nil, action: nil), \TaskbarSettings.showTrayVolume),
        (NSButton(checkboxWithTitle: "Network (Wi-Fi / Ethernet)", target: nil, action: nil), \TaskbarSettings.showTrayNetwork),
        (NSButton(checkboxWithTitle: "Bluetooth (on/off and devices)", target: nil, action: nil), \TaskbarSettings.showTrayBluetooth),
        (NSButton(checkboxWithTitle: "Battery (only on Macs with a battery)", target: nil, action: nil), \TaskbarSettings.showTrayBattery),
        (NSButton(checkboxWithTitle: "Keyboard language (switch input source)", target: nil, action: nil), \TaskbarSettings.showTrayInputSource),
        (NSButton(checkboxWithTitle: "Eject (only while a removable drive is connected)", target: nil, action: nil), \TaskbarSettings.showTrayEject)
    ]

    private let showDownloadsStackCheckbox = NSButton(checkboxWithTitle: "Show Downloads (recent downloads, after the pinned apps)", target: nil, action: nil)
    // WinDock: Quick Folders (Settings > Launcher).
    private let addQuickFolderButton = NSButton(title: "Add Quick Folder…", target: nil, action: nil)
    private var activeQuickFolderEditor: QuickFolderEditor?
    private let systemTrayToggleAllButton = NSButton(title: "Turn All Off", target: nil, action: nil)
    private let showZoneSeparatorsCheckbox = NSButton(checkboxWithTitle: "Show separator lines (pinned apps and tray icons)", target: nil, action: nil)
    private let showOverFullscreenAppsCheckbox = NSButton(checkboxWithTitle: "Show over full-screen apps", target: nil, action: nil)
    private let showOnAllMonitorsCheckbox = NSButton(checkboxWithTitle: "Show on all monitors", target: nil, action: nil)
    private let flashAttentionIndicatorsCheckbox = NSButton(checkboxWithTitle: "Flash apps that want attention", target: nil, action: nil)
    private let showProgressIndicatorsCheckbox = NSButton(checkboxWithTitle: "Show app progress indicators", target: nil, action: nil)
    private let enableActivityModeCheckbox = NSButton(checkboxWithTitle: "Activity mode (hold Control for CPU/RAM)", target: nil, action: nil)
    private let showSystemResourceWidgetCheckbox = NSButton(checkboxWithTitle: "Show system resource widget", target: nil, action: nil)
    private let showSystemResourceMemoryMetricCheckbox = NSButton(checkboxWithTitle: "Memory pressure", target: nil, action: nil)
    private let showSystemResourceCPUMetricCheckbox = NSButton(checkboxWithTitle: "CPU usage", target: nil, action: nil)
    private let showSystemResourceGPUMetricCheckbox = NSButton(checkboxWithTitle: "GPU usage", target: nil, action: nil)
    private let systemResourceCollapseAfterUseCheckbox = NSButton(checkboxWithTitle: "Fold in after opening Activity Monitor", target: nil, action: nil)
    private let showSystemResourceNetworkMetricCheckbox = NSButton(checkboxWithTitle: "Network speed and Ethernet health", target: nil, action: nil)
    private let systemResourceWidgetLocationPopupButton = NSPopUpButton()
    private let systemResourceWidgetDisplayPopupButton = NSPopUpButton()
    private let showSessionManagerWidgetCheckbox = NSButton(checkboxWithTitle: "Show SM widget", target: nil, action: nil)
    private let sessionManagerWidgetDisplayPopupButton = NSPopUpButton()
    private let enableWindowSwitcherCheckbox = NSButton(checkboxWithTitle: "Enable Alt-Tab / Option-Tab window switcher", target: nil, action: nil)
    private let enableBareCommandLauncherCheckbox = NSButton(checkboxWithTitle: "Enable Apps launcher shortcut", target: nil, action: nil)
    private let appsLauncherShortcutPopupButton = NSPopUpButton()
    private let enableSessionManagerPluginCheckbox = NSButton(checkboxWithTitle: "Enable Session Manager plugin", target: nil, action: nil)
    private let showSessionManagerAgentTitlesCheckbox = NSButton(checkboxWithTitle: "Use SM friendly names for agent tasks", target: nil, action: nil)
    private let showSessionManagerActivityIndicatorsCheckbox = NSButton(checkboxWithTitle: "Show SM activity indicators", target: nil, action: nil)
    private let animateSessionManagerActivityCheckbox = NSButton(checkboxWithTitle: "Animate working agents", target: nil, action: nil)
    private let enableSessionManagerTerminalActionsCheckbox = NSButton(checkboxWithTitle: "Enable Terminal actions", target: nil, action: nil)
    private let showSessionManagerActionButtonCheckbox = NSButton(checkboxWithTitle: "Show SM action button on agent tasks", target: nil, action: nil)

    private let launcherTableView = NSTableView()
    private let launcherScrollView = NSScrollView()
    private let removePinnedAppButton = NSButton(title: "Remove App", target: nil, action: nil)
    private let blacklistTableView = NSTableView()
    private let blacklistScrollView = NSScrollView()
    private let removeBlacklistButton = NSButton(title: "Remove", target: nil, action: nil)
    private let addBlacklistButton = NSButton(title: "Add...", target: nil, action: nil)

    private var blacklistEntries: [AppEntry] = []
    private var addSheetEntries: [AppEntry] = []
    private var widgetDisplayOptions: [CGDirectDisplayID?] = []
    private var sessionManagerWidgetDisplayOptions: [CGDirectDisplayID?] = []
    private var cancellables = Set<AnyCancellable>()

    init(
        settings: TaskbarSettings,
        pinnedAppManager: PinnedAppManager = PinnedAppManager(),
        blacklistManager: BlacklistManager
    ) {
        self.settings = settings
        self.pinnedAppManager = pinnedAppManager
        self.blacklistManager = blacklistManager
        super.init(frame: .zero)

        configureLayout()
        configureActions()
        bindSettings()
        bindPinnedApps()
        bindBlacklist()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func configureLayout() {
        tabView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(tabView)

        NSLayoutConstraint.activate([
            tabView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            tabView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            tabView.topAnchor.constraint(equalTo: topAnchor, constant: 16),
            tabView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -16)
        ])

        dockModePopupButton.addItems(withTitles: ["Independent", "Auto-Hide Dock", "Hide Dock"])
        layoutModePopupButton.addItems(withTitles: ["Full Width", "Full Width Rounded", "Centered Tasks", "Compact"])
        themeStylePopupButton.addItems(withTitles: themeStyleOptions.map { $0.1 })
        taskButtonStylePopupButton.addItems(withTitles: TaskButtonStyle.allCases.map { $0.title })
        startButtonIconPopupButton.addItems(withTitles: StartButtonIcon.allCases.map { StartButton.title(for: $0) })
        startButtonActionPopupButton.addItems(withTitles: StartButtonAction.allCases.map { StartButton.title(for: $0) })
        clockTimeFormatPopupButton.addItems(withTitles: ClockTimeFormat.allCases.map { (format) -> String in
            let name = format == .hour24 ? "24-hour" : "12-hour"
            return "\(name)  (\(ClockView.example(for: format)))"
        })
        clockFontPopupButton.addItems(withTitles: ClockFont.allCases.map { ClockView.title(for: $0) })
        desktopButtonIconPopupButton.addItems(withTitles: DesktopButtonIcon.allCases.map { DesktopButtonView.title(for: $0) })
        clockDateFormatPopupButton.addItems(withTitles: ClockDateFormat.allCases.map { ClockView.example(for: $0) })
        appsLauncherShortcutPopupButton.addItems(withTitles: ["Control-Option-Return", "Option-Space", "Control-Option-Space", "Tap Command"])
        systemResourceWidgetLocationPopupButton.addItems(withTitles: ["DeskBar Taskbar", "Menu Bar"])
        configureWidgetDisplayPopupButton()
        configureSessionManagerWidgetDisplayPopupButton()
        configureLauncherTableView()
        configureBlacklistTableView()

        let generalTab = NSTabViewItem(identifier: "general")
        generalTab.label = "General"
        generalTab.view = makeScrollableFormView(rows: [
            makeGroup("Startup", rows: [
                makeCheckboxRow(startAtLoginCheckbox)
            ]),
            makeGroup("Dock and menu bar", rows: [
                makeLabeledControlRow(label: "Dock mode", control: dockModePopupButton),
                makeLabeledControlRow(label: "Menu bar mode", control: menuBarModePopupButton),
                makeDescriptionLabel("Auto-Hide Menu Bar: the bar at the top of the screen slides away and comes back when you move the mouse to the top edge. DeskBar puts the setting back as it was when it quits. The first time, macOS asks if DeskBar may control System Events and System Preferences: click OK. On Catalina, System Preferences opens for a moment.")
            ]),
            makeGroup("Desktop icons", rows: [
                makeLabeledControlRow(label: "Desktop icons", control: desktopIconsButton),
                makeDescriptionLabel("Hides or shows all icons on the macOS desktop (the files stay in the Desktop folder). The button always shows what the next click does. You can also toggle this with a mouse shortcut: in Shortcuts, choose Hide / show desktop icons for a click, for example Start button → Middle click. Finder restarts for a moment each time.")
            ]),
            makeGroup("Backup and moving to another Mac", rows: [
                makeSettingsTransferRow(),
                makeDescriptionLabel("Export saves all settings, pinned apps and Quick Folders to one file. Import loads such a file and restarts DeskBar.")
            ])
        ])

        hoverDelayPopupButton.addItems(withTitles: TaskbarSettings.hoverDelayChoices.map { Self.hoverDelayTitle($0) })
        hoverContentPopupButton.addItems(withTitles: HoverContent.allCases.map { $0.title })
        hoverAnimationPopupButton.addItems(withTitles: ["Fade in", "Appear at once"])

        let appearanceTab = NSTabViewItem(identifier: "appearance")
        appearanceTab.label = "Appearance"
        appearanceTab.view = makeScrollableFormView(rows: [
            makeGroup("Look", rows: [
                makeLabeledControlRow(label: "Theme", control: themeStylePopupButton),
                makeCheckboxRow(useAccentColorCheckbox),
                makeDescriptionLabel("Paints the active window with the accent colour from System Preferences > General (Yellow Tab and Brushed Metal), or tints the whole plastic (Bondi Blue) or glass (Aero Glass). Greyed out when the theme has its own fixed colours."),
                makeLabeledControlRow(label: "Window buttons", control: taskButtonStylePopupButton),
                makeLabeledControlRow(label: "DeskBar layout", control: layoutModePopupButton)
            ]),
            makeGroup("Size", rows: [
                makeLabeledControlRow(label: "Size", control: sizePresetControl),
                makeDescriptionLabel("Small (16 pt icons) gives the most screen space, for example on a MacBook. Medium (24 pt icons) is the standard size, Large uses 32 pt icons. A preset sets the sliders below; adjust them afterwards if you like (the preset then shows as unselected)."),
                makeLabeledControlRow(label: "Taskbar height", control: taskbarHeightSlider),
                makeLabeledControlRow(label: "Title font size", control: titleFontSizeSlider),
                makeLabeledControlRow(label: "Icon size", control: taskIconSizeSlider),
                makeLabeledControlRow(label: "Max task width", control: maxTaskWidthSlider),
                makeButtonRow(dynamicTaskResizeCheckbox),
                makeDescriptionLabel("Window buttons keep the max width while there is room and shrink equally as you open more windows. The slider is locked while this is on."),
                makeButtonRow(resetAppearanceSlidersButton)
            ]),
            makeGroup("Window buttons", rows: [
                makeCheckboxRow(showTitlesCheckbox),
                makeCheckboxRow(showZoneSeparatorsCheckbox)
            ]),
            makeGroup("Hover over window buttons", rows: [
                makeCheckboxRow(hoverEnabledCheckbox),
                makeDescriptionLabel("Turn this off to show nothing at all when you rest the pointer on a window button."),
                makeLabeledControlRow(label: "Delay", control: hoverDelayPopupButton),
                makeLabeledControlRow(label: "Show", control: hoverContentPopupButton, controlWidth: 340),
                makeDescriptionLabel("Live preview needs the Screen Recording permission. With buttons, a small – and ✕ minimize or close the window straight from the preview. The info card and the title need no permission. Click a preview, card or title to switch to that window."),
                makeLabeledControlRow(label: "Animation", control: hoverAnimationPopupButton),
                makeLabeledControlRow(label: "Preview size", control: thumbnailSizeSlider),
                makeCheckboxRow(hoverShowsAllWindowsCheckbox),
                makeCheckboxRow(hoverHighlightCheckbox)
            ]),
            makeGroup("Peek and media", rows: [
                makeCheckboxRow(hoverPeekCheckbox),
                makeDescriptionLabel("Peek dims the screen and shows the window at its real place and size while the pointer rests on its preview, like Aero Peek on Windows. Needs the Screen Recording permission."),
                makeCheckboxRow(hoverMediaControlsCheckbox)
            ]),
            makeGroup("Names on the taskbar", rows: [
                makeCheckboxRow(hoverShowsNamesCheckbox),
                makeDescriptionLabel("Names appear after the same delay. If a change doesn't apply right away, restart DeskBar.")
            ])
        ])

        groupingModePopupButton.addItems(withTitles: ["Never", "Automatic", "Always"])

        let behaviorTab = NSTabViewItem(identifier: "behavior")
        behaviorTab.label = "Behavior"
        behaviorTab.view = makeScrollableFormView(rows: [
            makeGroup("Window buttons", rows: [
                makeLabeledControlRow(label: "Window grouping", control: groupingModePopupButton),
                makeCheckboxRow(dragReorderCheckbox),
                makeLabeledControlRow(label: "Click active window", control: activeClickModeControl),
                makeDescriptionLabel("Sets the left click on window buttons in the Shortcuts tab. Hide works like Cmd-H: no animation, and all windows of that app are hidden. The button stays in the taskbar; click it again to bring the app back.")
            ]),
            makeGroup("Indicators", rows: [
                makeCheckboxRow(flashAttentionIndicatorsCheckbox),
                makeCheckboxRow(showProgressIndicatorsCheckbox),
                makeCheckboxRow(enableActivityModeCheckbox)
            ]),
            makeGroup("Screens", rows: [
                makeCheckboxRow(showOverFullscreenAppsCheckbox),
                makeCheckboxRow(showOnAllMonitorsCheckbox)
            ]),
            makeGroup("Switching and launching", rows: [
                makeCheckboxRow(enableWindowSwitcherCheckbox),
                makeCheckboxRow(enableBareCommandLauncherCheckbox),
                makeLabeledControlRow(label: "Apps launcher shortcut", control: appsLauncherShortcutPopupButton)
            ])
        ])

        let widgetsTab = NSTabViewItem(identifier: "widgets")
        widgetsTab.label = "Widgets"
        // WinDock: Start button and Clock live here too; the tab scrolls because it is
        // taller than the settings window. Session Manager widget rows were removed.
        widgetsTab.view = makeScrollableFormView(rows: [
            makeGroup("Start button", rows: [
                makeCheckboxRow(showStartButtonCheckbox),
                makeLabeledControlRow(label: "Icon", control: startButtonIconPopupButton),
                makeButtonRow(chooseStartButtonImageButton),
                makeLabeledControlRow(label: "Opens", control: startButtonActionPopupButton),
                makeDescriptionLabel("Right-click the Start button for a quick way to change what it opens.")
            ]),
            makeGroup("Clock", rows: [
                makeCheckboxRow(showClockCheckbox),
                makeLabeledControlRow(label: "Time format", control: clockTimeFormatPopupButton),
                makeLabeledControlRow(label: "Font", control: clockFontPopupButton),
                makeLabeledControlRow(label: "Font size", control: clockFontSizeSlider),
                makeCheckboxRow(clockShowDateCheckbox),
                makeLabeledControlRow(label: "Date format", control: clockDateFormatPopupButton),
                makeDescriptionLabel("Click the clock to open Calendar.")
            ]),
            makeGroup("Desktop button", rows: [
                makeCheckboxRow(showDesktopButtonCheckbox),
                makeLabeledControlRow(label: "Icon", control: desktopButtonIconPopupButton),
                makeDescriptionLabel("To change what the button does on a left, middle or right click, open the Shortcuts tab (Desktop button). By default a click minimizes all windows; click again to bring them back.")
            ]),
            makeGroup("System tray", rows: makeSystemTrayRows()),
            makeSectionedGroup("Screen capture", sections: [
                (title: "Widget and buttons", rows: screenCapturePanel.widgetRows),
                (title: "Capturing", rows: screenCapturePanel.captureRows),
                (title: "Recent captures", rows: screenCapturePanel.recentsRows),
                (title: "Text and colours", rows: screenCapturePanel.extraRows)
            ]),
            makeSectionedGroup("Quick commands", sections: [
                (title: "Widget", rows: quickCommandPanel.widgetRows),
                (title: "Your commands", rows: quickCommandPanel.commandRows)
            ]),
            makeGroup("Now playing", rows: nowPlayingPanel.rows),
            makeGroup("Desktops", rows: makeDesktopsWidgetRows()),
            makeGroup("System resources", rows: [
                makeCheckboxRow(showSystemResourceWidgetCheckbox),
                makeLabeledControlRow(label: "Location", control: systemResourceWidgetLocationPopupButton),
                makeLabeledControlRow(label: "Show on", control: systemResourceWidgetDisplayPopupButton),
                makeCheckboxRow(showSystemResourceMemoryMetricCheckbox),
                makeCheckboxRow(showSystemResourceCPUMetricCheckbox),
                makeCheckboxRow(showSystemResourceGPUMetricCheckbox),
                makeCheckboxRow(showSystemResourceNetworkMetricCheckbox),
                makeCheckboxRow(systemResourceCollapseAfterUseCheckbox),
                WidgetTintRow(widget: .systemResources)
            ])
        ])

        let pluginsTab = NSTabViewItem(identifier: "plugins")
        pluginsTab.label = "Plugins"
        pluginsTab.view = makeScrollableFormView(rows: [
            makeGroup("Session Manager", rows: [
                makeCheckboxRow(enableSessionManagerPluginCheckbox),
                makeCheckboxRow(showSessionManagerAgentTitlesCheckbox),
                makeCheckboxRow(showSessionManagerActivityIndicatorsCheckbox),
                makeCheckboxRow(animateSessionManagerActivityCheckbox),
                makeCheckboxRow(enableSessionManagerTerminalActionsCheckbox),
                makeCheckboxRow(showSessionManagerActionButtonCheckbox)
            ])
        ])

        let shortcutsTab = NSTabViewItem(identifier: "shortcuts")
        shortcutsTab.label = "Shortcuts"
        shortcutsTab.view = makeScrollableFormView(rows: makeShortcutRows())

        let launcherTab = NSTabViewItem(identifier: "launcher")
        launcherTab.label = "Launcher"
        launcherTab.view = makeLauncherView()

        let blacklistTab = NSTabViewItem(identifier: "blacklist")
        blacklistTab.label = "Blacklist"
        blacklistTab.view = makeBlacklistView()

        let trayTab = NSTabViewItem(identifier: "tray")
        trayTab.label = "App Tray"
        trayTab.view = makeScrollableFormView(rows: [
            makeGroup("App tray", subtitle: "Small icons for apps that run without a window", rows: [
                makeCheckboxRow(showAppTrayCheckbox),
                makeDescriptionLabel("The app tray sits left of the system tray and shows an icon for each app that is running but has no open window, for example after you closed the last window of an app that keeps running. Click an icon to open the app; right-click it for a menu. Turn it off to remove all these icons from the taskbar (minimized windows still show up). This is not the system tray with the volume, Wi-Fi and so on: that one is set in Widgets → System tray."),
                makeDescriptionLabel("What a left, middle or right click on an icon does is set in Shortcuts → App tray icon.")
            ]),
            makeGroup("Choose which apps are shown", rows: [
                makeCheckboxRow(enableTrayIconHidingCheckbox),
                makeDescriptionLabel("Untick an app to hide its icon from the app tray. The list shows the normal apps that are running now and the ones you have hidden. Hidden apps keep running, and their window buttons and minimized windows remain available. An app with open windows has window buttons instead, so it only shows up in the tray when it has none. Turning the box above off shows all icons again without forgetting your choices."),
                appTrayListView,
                makeButtonRow(showAllHiddenTrayAppsButton)
            ])
        ])

        // WinDock: the Plugins tab (Session Manager) is not shown.
        _ = pluginsTab
        let visibleTabs = [generalTab, appearanceTab, behaviorTab, widgetsTab, shortcutsTab, launcherTab, trayTab, blacklistTab]
        visibleTabs.forEach(tabView.addTabViewItem)
    }

    private func configureWidgetDisplayPopupButton() {
        systemResourceWidgetDisplayPopupButton.removeAllItems()
        widgetDisplayOptions = [nil]
        systemResourceWidgetDisplayPopupButton.addItem(withTitle: "All Displays")

        let screenOptions = NSScreen.screens.compactMap { screen -> (String, CGDirectDisplayID)? in
            guard let displayID = ScreenGeometry.displayID(for: screen) else {
                return nil
            }

            return ("\(screen.localizedName) (\(displayID))", displayID)
        }

        for (title, displayID) in screenOptions {
            widgetDisplayOptions.append(displayID)
            systemResourceWidgetDisplayPopupButton.addItem(withTitle: title)
        }

        if let pinnedDisplayID = settings.systemResourceWidgetPinnedDisplayID,
           !widgetDisplayOptions.contains(where: { $0 == pinnedDisplayID }) {
            widgetDisplayOptions.append(pinnedDisplayID)
            systemResourceWidgetDisplayPopupButton.addItem(withTitle: "Display \(pinnedDisplayID) (Disconnected)")
        }
    }

    private func configureSessionManagerWidgetDisplayPopupButton() {
        sessionManagerWidgetDisplayPopupButton.removeAllItems()
        sessionManagerWidgetDisplayOptions = [nil]
        sessionManagerWidgetDisplayPopupButton.addItem(withTitle: "All Displays")

        let screenOptions = NSScreen.screens.compactMap { screen -> (String, CGDirectDisplayID)? in
            guard let displayID = ScreenGeometry.displayID(for: screen) else {
                return nil
            }

            return ("\(screen.localizedName) (\(displayID))", displayID)
        }

        for (title, displayID) in screenOptions {
            sessionManagerWidgetDisplayOptions.append(displayID)
            sessionManagerWidgetDisplayPopupButton.addItem(withTitle: title)
        }

        if let pinnedDisplayID = settings.sessionManagerWidgetPinnedDisplayID,
           !sessionManagerWidgetDisplayOptions.contains(where: { $0 == pinnedDisplayID }) {
            sessionManagerWidgetDisplayOptions.append(pinnedDisplayID)
            sessionManagerWidgetDisplayPopupButton.addItem(withTitle: "Display \(pinnedDisplayID) (Disconnected)")
        }
    }

    private func configureLauncherTableView() {
        let iconColumn = NSTableColumn(identifier: LauncherColumn.icon)
        iconColumn.title = ""
        iconColumn.width = 44
        iconColumn.minWidth = 44
        iconColumn.maxWidth = 44

        let nameColumn = NSTableColumn(identifier: LauncherColumn.name)
        nameColumn.title = "Name"
        nameColumn.width = 150

        let bundleIdentifierColumn = NSTableColumn(identifier: LauncherColumn.bundleIdentifier)
        bundleIdentifierColumn.title = "Bundle ID / kind"
        bundleIdentifierColumn.width = 250

        let actionsColumn = NSTableColumn(identifier: LauncherColumn.actions)
        actionsColumn.title = ""
        actionsColumn.width = 130
        actionsColumn.minWidth = 130
        actionsColumn.maxWidth = 130
        // Only the Bundle ID / kind column stretches, so the table has no empty strip at the right.
        iconColumn.resizingMask = []
        nameColumn.resizingMask = []
        actionsColumn.resizingMask = []
        bundleIdentifierColumn.resizingMask = .autoresizingMask
        launcherTableView.columnAutoresizingStyle = .uniformColumnAutoresizingStyle

        launcherTableView.addTableColumn(iconColumn)
        launcherTableView.addTableColumn(nameColumn)
        launcherTableView.addTableColumn(bundleIdentifierColumn)
        launcherTableView.addTableColumn(actionsColumn)
        launcherTableView.headerView = NSTableHeaderView()
        launcherTableView.usesAlternatingRowBackgroundColors = true
        launcherTableView.allowsMultipleSelection = false
        launcherTableView.allowsEmptySelection = true
        launcherTableView.rowHeight = 36
        launcherTableView.delegate = self
        launcherTableView.dataSource = self
        launcherTableView.registerForDraggedTypes([Self.launcherPasteboardType])
        launcherTableView.setDraggingSourceOperationMask(.move, forLocal: true)
        launcherTableView.draggingDestinationFeedbackStyle = .gap

        launcherScrollView.translatesAutoresizingMaskIntoConstraints = false
        launcherScrollView.borderType = .bezelBorder
        launcherScrollView.hasVerticalScroller = true
        launcherScrollView.documentView = launcherTableView
    }

    private func configureBlacklistTableView() {
        let appColumn = NSTableColumn(identifier: BlacklistColumn.app)
        appColumn.title = "App"
        appColumn.width = 240

        let bundleIdentifierColumn = NSTableColumn(identifier: BlacklistColumn.bundleIdentifier)
        bundleIdentifierColumn.title = "Bundle ID"
        bundleIdentifierColumn.width = 300

        blacklistTableView.addTableColumn(appColumn)
        blacklistTableView.addTableColumn(bundleIdentifierColumn)
        blacklistTableView.headerView = NSTableHeaderView()
        blacklistTableView.usesAlternatingRowBackgroundColors = true
        blacklistTableView.allowsMultipleSelection = false
        blacklistTableView.allowsEmptySelection = true
        blacklistTableView.rowHeight = 36
        blacklistTableView.delegate = self
        blacklistTableView.dataSource = self

        blacklistScrollView.translatesAutoresizingMaskIntoConstraints = false
        blacklistScrollView.borderType = .bezelBorder
        blacklistScrollView.hasVerticalScroller = true
        blacklistScrollView.documentView = blacklistTableView
    }

    private func configureActions() {
        showAppTrayCheckbox.target = self
        showAppTrayCheckbox.action = #selector(showAppTrayChanged(_:))
        enableTrayIconHidingCheckbox.target = self
        enableTrayIconHidingCheckbox.action = #selector(enableTrayIconHidingChanged(_:))
        showAllHiddenTrayAppsButton.target = self
        showAllHiddenTrayAppsButton.action = #selector(showAllHiddenTrayApps(_:))
        menuBarModePopupButton.addItems(withTitles: ["Independent", "Auto-Hide Menu Bar"])
        desktopIconsButton.target = self
        desktopIconsButton.action = #selector(desktopIconsClicked(_:))
        desktopIconsButton.bezelStyle = .rounded
        refreshDesktopIconsButton()
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshDesktopIconsButton()
        }
        menuBarModePopupButton.target = self
        menuBarModePopupButton.action = #selector(menuBarModeChanged(_:))
        startAtLoginCheckbox.target = self
        startAtLoginCheckbox.action = #selector(startAtLoginChanged(_:))

        dockModePopupButton.target = self
        dockModePopupButton.action = #selector(dockModeChanged(_:))

        taskbarHeightSlider.target = self
        taskbarHeightSlider.action = #selector(taskbarHeightChanged(_:))

        layoutModePopupButton.target = self
        layoutModePopupButton.action = #selector(layoutModeChanged(_:))
        useAccentColorCheckbox.target = self
        useAccentColorCheckbox.action = #selector(useAccentColorChanged(_:))
        themeStylePopupButton.target = self
        themeStylePopupButton.action = #selector(themeStyleChanged(_:))
        taskButtonStylePopupButton.target = self
        taskButtonStylePopupButton.action = #selector(taskButtonStyleChanged(_:))
        for control in [hoverEnabledCheckbox, hoverShowsAllWindowsCheckbox, hoverPeekCheckbox, hoverMediaControlsCheckbox,
                        hoverHighlightCheckbox, hoverShowsNamesCheckbox, hoverDelayPopupButton, hoverContentPopupButton,
                        hoverAnimationPopupButton] as [NSControl] {
            control.target = self
            control.action = #selector(hoverSettingChanged(_:))
        }
        showDesktopButtonCheckbox.target = self
        showDesktopButtonCheckbox.action = #selector(showDesktopButtonChanged(_:))
        desktopButtonIconPopupButton.target = self
        desktopButtonIconPopupButton.action = #selector(desktopButtonIconChanged(_:))
        showClockCheckbox.target = self
        showClockCheckbox.action = #selector(showClockChanged(_:))
        clockTimeFormatPopupButton.target = self
        clockTimeFormatPopupButton.action = #selector(clockTimeFormatChanged(_:))
        clockFontPopupButton.target = self
        clockFontPopupButton.action = #selector(clockFontChanged(_:))
        clockFontSizeSlider.target = self
        clockFontSizeSlider.action = #selector(clockFontSizeChanged(_:))
        clockShowDateCheckbox.target = self
        clockShowDateCheckbox.action = #selector(clockShowDateChanged(_:))
        clockDateFormatPopupButton.target = self
        clockDateFormatPopupButton.action = #selector(clockDateFormatChanged(_:))
        showStartButtonCheckbox.target = self
        showStartButtonCheckbox.action = #selector(showStartButtonChanged(_:))
        startButtonIconPopupButton.target = self
        startButtonIconPopupButton.action = #selector(startButtonIconChanged(_:))
        chooseStartButtonImageButton.target = self
        chooseStartButtonImageButton.action = #selector(chooseStartButtonImage(_:))
        startButtonActionPopupButton.target = self
        startButtonActionPopupButton.action = #selector(startButtonActionChanged(_:))

        taskIconSizeSlider.target = self
        taskIconSizeSlider.action = #selector(taskIconSizeChanged(_:))
        taskIconSizeSlider.numberOfTickMarks = 7
        sizePresetControl.target = self
        sizePresetControl.action = #selector(sizePresetChanged(_:))
        taskIconSizeSlider.allowsTickMarkValuesOnly = true
        titleFontSizeSlider.target = self
        titleFontSizeSlider.action = #selector(titleFontSizeChanged(_:))

        dynamicTaskResizeCheckbox.target = self
        dynamicTaskResizeCheckbox.action = #selector(dynamicTaskResizeChanged(_:))
        maxTaskWidthSlider.target = self
        maxTaskWidthSlider.action = #selector(maxTaskWidthChanged(_:))

        showTitlesCheckbox.target = self
        showTitlesCheckbox.action = #selector(showTitlesChanged(_:))

        thumbnailSizeSlider.target = self
        thumbnailSizeSlider.action = #selector(thumbnailSizeChanged(_:))

        resetAppearanceSlidersButton.target = self
        resetAppearanceSlidersButton.action = #selector(resetAppearanceSliders(_:))

        hoverDelaySlider.target = self
        hoverDelaySlider.action = #selector(hoverDelayChanged(_:))

        groupingModePopupButton.target = self
        groupingModePopupButton.action = #selector(groupingModeChanged(_:))

        dragReorderCheckbox.target = self
        dragReorderCheckbox.action = #selector(dragReorderChanged(_:))

        activeClickModeControl.target = self
        activeClickModeControl.action = #selector(activeClickModeChanged(_:))
        showZoneSeparatorsCheckbox.target = self
        showZoneSeparatorsCheckbox.action = #selector(showZoneSeparatorsChanged(_:))

        showOverFullscreenAppsCheckbox.target = self
        showOverFullscreenAppsCheckbox.action = #selector(showOverFullscreenAppsChanged(_:))

        showOnAllMonitorsCheckbox.target = self
        showOnAllMonitorsCheckbox.action = #selector(showOnAllMonitorsChanged(_:))

        flashAttentionIndicatorsCheckbox.target = self
        flashAttentionIndicatorsCheckbox.action = #selector(flashAttentionIndicatorsChanged(_:))

        showProgressIndicatorsCheckbox.target = self
        showProgressIndicatorsCheckbox.action = #selector(showProgressIndicatorsChanged(_:))

        enableActivityModeCheckbox.target = self
        enableActivityModeCheckbox.action = #selector(enableActivityModeChanged(_:))

        showSystemResourceWidgetCheckbox.target = self
        showSystemResourceWidgetCheckbox.action = #selector(showSystemResourceWidgetChanged(_:))

        showSystemResourceMemoryMetricCheckbox.target = self
        showSystemResourceMemoryMetricCheckbox.action = #selector(showSystemResourceMemoryMetricChanged(_:))

        showSystemResourceCPUMetricCheckbox.target = self
        showSystemResourceCPUMetricCheckbox.action = #selector(showSystemResourceCPUMetricChanged(_:))

        showSystemResourceGPUMetricCheckbox.target = self
        showSystemResourceGPUMetricCheckbox.action = #selector(showSystemResourceGPUMetricChanged(_:))

        systemResourceCollapseAfterUseCheckbox.target = self
        systemResourceCollapseAfterUseCheckbox.action = #selector(systemResourceCollapseAfterUseChanged(_:))
        showSystemResourceNetworkMetricCheckbox.target = self
        showSystemResourceNetworkMetricCheckbox.action = #selector(showSystemResourceNetworkMetricChanged(_:))

        systemResourceWidgetLocationPopupButton.target = self
        systemResourceWidgetLocationPopupButton.action = #selector(systemResourceWidgetLocationChanged(_:))

        systemResourceWidgetDisplayPopupButton.target = self
        systemResourceWidgetDisplayPopupButton.action = #selector(systemResourceWidgetDisplayChanged(_:))

        showSessionManagerWidgetCheckbox.target = self
        showSessionManagerWidgetCheckbox.action = #selector(showSessionManagerWidgetChanged(_:))

        sessionManagerWidgetDisplayPopupButton.target = self
        sessionManagerWidgetDisplayPopupButton.action = #selector(sessionManagerWidgetDisplayChanged(_:))

        enableWindowSwitcherCheckbox.target = self
        enableWindowSwitcherCheckbox.action = #selector(enableWindowSwitcherChanged(_:))

        enableBareCommandLauncherCheckbox.target = self
        enableBareCommandLauncherCheckbox.action = #selector(enableBareCommandLauncherChanged(_:))

        appsLauncherShortcutPopupButton.target = self
        appsLauncherShortcutPopupButton.action = #selector(appsLauncherShortcutChanged(_:))

        enableSessionManagerPluginCheckbox.target = self
        enableSessionManagerPluginCheckbox.action = #selector(enableSessionManagerPluginChanged(_:))

        showSessionManagerAgentTitlesCheckbox.target = self
        showSessionManagerAgentTitlesCheckbox.action = #selector(showSessionManagerAgentTitlesChanged(_:))

        showSessionManagerActivityIndicatorsCheckbox.target = self
        showSessionManagerActivityIndicatorsCheckbox.action = #selector(showSessionManagerActivityIndicatorsChanged(_:))

        animateSessionManagerActivityCheckbox.target = self
        animateSessionManagerActivityCheckbox.action = #selector(animateSessionManagerActivityChanged(_:))

        enableSessionManagerTerminalActionsCheckbox.target = self
        enableSessionManagerTerminalActionsCheckbox.action = #selector(enableSessionManagerTerminalActionsChanged(_:))

        showSessionManagerActionButtonCheckbox.target = self
        showSessionManagerActionButtonCheckbox.action = #selector(showSessionManagerActionButtonChanged(_:))

        removePinnedAppButton.target = self
        removePinnedAppButton.action = #selector(removePinnedApp(_:))

        removeBlacklistButton.target = self
        removeBlacklistButton.action = #selector(removeBlacklistEntry(_:))

        addBlacklistButton.target = self
        addBlacklistButton.action = #selector(showAddBlacklistSheet(_:))
    }

    private func bindSettings() {
        settings.$enableTrayIconHiding
            .receive(on: RunLoop.main)
            .sink { [weak self] value in self?.enableTrayIconHidingCheckbox.state = value ? .on : .off }
            .store(in: &cancellables)
        settings.$showAppTray
            .receive(on: RunLoop.main)
            .sink { [weak self] value in self?.showAppTrayCheckbox.state = value ? .on : .off }
            .store(in: &cancellables)
        settings.$hiddenTrayApps
            .receive(on: RunLoop.main)
            .sink { [weak self] apps in self?.showAllHiddenTrayAppsButton.isEnabled = !apps.isEmpty }
            .store(in: &cancellables)
        settings.$startAtLogin
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.startAtLoginCheckbox.state = value ? .on : .off
            }
            .store(in: &cancellables)

        settings.$autoHideMenuBar
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.menuBarModePopupButton.selectItem(at: value ? 1 : 0)
            }
            .store(in: &cancellables)

        settings.$dockMode
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                let index: Int
                switch value {
                case .independent:
                    index = 0
                case .autoHide:
                    index = 1
                case .hidden:
                    index = 2
                }

                self?.dockModePopupButton.selectItem(at: index)
            }
            .store(in: &cancellables)

        settings.$taskbarHeight
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.taskbarHeightSlider.doubleValue = Double(value)
            }
            .store(in: &cancellables)

        // WinDock: highlight the size preset that matches the current sliders.
        Publishers.MergeMany([
            settings.$taskbarHeight.map { _ in () }.eraseToAnyPublisher(),
            settings.$taskIconSize.map { _ in () }.eraseToAnyPublisher(),
            settings.$titleFontSize.map { _ in () }.eraseToAnyPublisher(),
            settings.$clockFontSize.map { _ in () }.eraseToAnyPublisher(),
            settings.$maxTaskWidth.map { _ in () }.eraseToAnyPublisher()
        ])
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateSizePresetControl()
            }
            .store(in: &cancellables)

        settings.$clickActions
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateShortcutPopupButtons()
                self?.updateActiveClickModeControl()
            }
            .store(in: &cancellables)

        settings.$showDesktopButton
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.showDesktopButtonCheckbox.state = value ? .on : .off
                self?.desktopButtonIconPopupButton.isEnabled = value
            }
            .store(in: &cancellables)

        settings.$desktopButtonIcon
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                if let index = DesktopButtonIcon.allCases.firstIndex(of: value) {
                    self?.desktopButtonIconPopupButton.selectItem(at: index)
                }
            }
            .store(in: &cancellables)

        settings.$showClock
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateClockControls()
            }
            .store(in: &cancellables)

        settings.$clockShowDate
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateClockControls()
            }
            .store(in: &cancellables)

        settings.$clockTimeFormat
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                if let index = ClockTimeFormat.allCases.firstIndex(of: value) {
                    self?.clockTimeFormatPopupButton.selectItem(at: index)
                }
            }
            .store(in: &cancellables)

        settings.$clockFont
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                if let index = ClockFont.allCases.firstIndex(of: value) {
                    self?.clockFontPopupButton.selectItem(at: index)
                }
            }
            .store(in: &cancellables)

        settings.$clockFontSize
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.clockFontSizeSlider.doubleValue = Double(value)
            }
            .store(in: &cancellables)

        settings.$clockDateFormat
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                if let index = ClockDateFormat.allCases.firstIndex(of: value) {
                    self?.clockDateFormatPopupButton.selectItem(at: index)
                }
            }
            .store(in: &cancellables)

        settings.$showStartButton
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.showStartButtonCheckbox.state = value ? .on : .off
                self?.startButtonIconPopupButton.isEnabled = value
                self?.chooseStartButtonImageButton.isEnabled = value
                self?.startButtonActionPopupButton.isEnabled = value
            }
            .store(in: &cancellables)

        settings.$startButtonIcon
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                guard let index = StartButtonIcon.allCases.firstIndex(of: value) else {
                    return
                }
                self?.startButtonIconPopupButton.selectItem(at: index)
            }
            .store(in: &cancellables)

        settings.$startButtonAction
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                guard let index = StartButtonAction.allCases.firstIndex(of: value) else {
                    return
                }
                self?.startButtonActionPopupButton.selectItem(at: index)
            }
            .store(in: &cancellables)

        settings.themeAppearanceChanges
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self = self else {
                    return
                }
                self.useAccentColorCheckbox.isEnabled = self.settings.themeSupportsAccent
                self.useAccentColorCheckbox.state = self.settings.usesAccentColor ? .on : .off
            }
            .store(in: &cancellables)

        settings.$themeStyle
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                guard let self = self,
                      let index = self.themeStyleOptions.firstIndex(where: { $0.0 == value }) else {
                    return
                }
                self.themeStylePopupButton.selectItem(at: index)
            }
            .store(in: &cancellables)

        Publishers.MergeMany([
            settings.$hoverEnabled.map { _ in () }.eraseToAnyPublisher(),
            settings.$hoverDelay.map { _ in () }.eraseToAnyPublisher(),
            settings.$hoverContent.map { _ in () }.eraseToAnyPublisher(),
            settings.$hoverFades.map { _ in () }.eraseToAnyPublisher(),
            settings.$hoverShowsAllWindows.map { _ in () }.eraseToAnyPublisher(),
            settings.$hoverPeek.map { _ in () }.eraseToAnyPublisher(),
            settings.$hoverMediaControls.map { _ in () }.eraseToAnyPublisher(),
            settings.$hoverHighlight.map { _ in () }.eraseToAnyPublisher(),
            settings.$hoverShowsNames.map { _ in () }.eraseToAnyPublisher()
        ])
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateHoverControls()
            }
            .store(in: &cancellables)

        settings.$taskButtonStyle
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.taskButtonStylePopupButton.selectItem(at: TaskButtonStyle.allCases.firstIndex(of: value) ?? 0)
            }
            .store(in: &cancellables)

        settings.$layoutMode
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                let index: Int
                switch value {
                case .fullWidth:
                    index = 0
                case .fullWidthGlass:
                    index = 1
                case .compact:
                    index = 2
                case .compactGlass:
                    index = 3
                }

                self?.layoutModePopupButton.selectItem(at: index)
            }
            .store(in: &cancellables)

        settings.$titleFontSize
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.titleFontSizeSlider.doubleValue = Double(value)
            }
            .store(in: &cancellables)

        settings.$taskIconSize
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.taskIconSizeSlider.doubleValue = Double(value)
            }
            .store(in: &cancellables)

        settings.$maxTaskWidth
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.maxTaskWidthSlider.doubleValue = Double(value)
            }
            .store(in: &cancellables)

        settings.$dynamicTaskResize
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.dynamicTaskResizeCheckbox.state = value ? .on : .off
                self?.maxTaskWidthSlider.isEnabled = !value
            }
            .store(in: &cancellables)

        settings.$showTitles
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.showTitlesCheckbox.state = value ? .on : .off
            }
            .store(in: &cancellables)

        settings.$thumbnailSize
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.thumbnailSizeSlider.doubleValue = Double(value)
            }
            .store(in: &cancellables)

        settings.$hoverDelay
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.hoverDelaySlider.doubleValue = value * 1000
            }
            .store(in: &cancellables)

        settings.$groupingMode
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                let index: Int
                switch value {
                case .never:
                    index = 0
                case .automatic:
                    index = 1
                case .always:
                    index = 2
                }

                self?.groupingModePopupButton.selectItem(at: index)
            }
            .store(in: &cancellables)

        settings.$dragReorder
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.dragReorderCheckbox.state = value ? .on : .off
            }
            .store(in: &cancellables)


        settings.$quickFolders
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.reloadLauncherTable()
            }
            .store(in: &cancellables)

        settings.$showZoneSeparators
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.showZoneSeparatorsCheckbox.state = value ? .on : .off
            }
            .store(in: &cancellables)

        settings.$showOverFullScreenApps
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.showOverFullscreenAppsCheckbox.state = value ? .on : .off
            }
            .store(in: &cancellables)

        settings.$showOnAllMonitors
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.showOnAllMonitorsCheckbox.state = value ? .on : .off
            }
            .store(in: &cancellables)

        settings.$flashAttentionIndicators
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.flashAttentionIndicatorsCheckbox.state = value ? .on : .off
            }
            .store(in: &cancellables)

        settings.$showProgressIndicators
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.showProgressIndicatorsCheckbox.state = value ? .on : .off
            }
            .store(in: &cancellables)

        settings.$enableActivityMode
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.enableActivityModeCheckbox.state = value ? .on : .off
            }
            .store(in: &cancellables)

        settings.$showSystemResourceWidget
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.showSystemResourceWidgetCheckbox.state = value ? .on : .off
                self?.updateWidgetControlsState()
            }
            .store(in: &cancellables)

        settings.$showSystemResourceMemoryMetric
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.showSystemResourceMemoryMetricCheckbox.state = value ? .on : .off
            }
            .store(in: &cancellables)

        settings.$showSystemResourceCPUMetric
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.showSystemResourceCPUMetricCheckbox.state = value ? .on : .off
            }
            .store(in: &cancellables)

        settings.$showSystemResourceGPUMetric
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.showSystemResourceGPUMetricCheckbox.state = value ? .on : .off
            }
            .store(in: &cancellables)

        settings.$systemResourceWidgetCollapseAfterUse
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.systemResourceCollapseAfterUseCheckbox.state = value ? .on : .off
            }
            .store(in: &cancellables)

        settings.$showSystemResourceNetworkMetric
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.showSystemResourceNetworkMetricCheckbox.state = value ? .on : .off
            }
            .store(in: &cancellables)

        settings.$systemResourceWidgetLocation
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.systemResourceWidgetLocationPopupButton.selectItem(at: value == .menuBar ? 1 : 0)
                self?.updateWidgetControlsState()
            }
            .store(in: &cancellables)

        settings.$systemResourceWidgetPinnedDisplayID
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateWidgetDisplayPopupSelection()
            }
            .store(in: &cancellables)

        settings.$showSessionManagerWidget
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.showSessionManagerWidgetCheckbox.state = value ? .on : .off
                self?.updateWidgetControlsState()
            }
            .store(in: &cancellables)

        settings.$sessionManagerWidgetPinnedDisplayID
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateSessionManagerWidgetDisplayPopupSelection()
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.configureWidgetDisplayPopupButton()
                self?.updateWidgetDisplayPopupSelection()
                self?.configureSessionManagerWidgetDisplayPopupButton()
                self?.updateSessionManagerWidgetDisplayPopupSelection()
            }
            .store(in: &cancellables)

        settings.$enableWindowSwitcher
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.enableWindowSwitcherCheckbox.state = value ? .on : .off
            }
            .store(in: &cancellables)

        settings.$enableBareCommandLauncher
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.enableBareCommandLauncherCheckbox.state = value ? .on : .off
                self?.appsLauncherShortcutPopupButton.isEnabled = value
            }
            .store(in: &cancellables)

        settings.$appsLauncherShortcut
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                let index: Int
                switch value {
                case .controlOptionReturn:
                    index = 0
                case .optionSpace:
                    index = 1
                case .controlOptionSpace:
                    index = 2
                case .commandTap:
                    index = 3
                }

                self?.appsLauncherShortcutPopupButton.selectItem(at: index)
            }
            .store(in: &cancellables)

        settings.$enableSessionManagerPlugin
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.enableSessionManagerPluginCheckbox.state = value ? .on : .off
                self?.updateSessionManagerPluginControlsState()
                self?.updateWidgetControlsState()
            }
            .store(in: &cancellables)

        settings.$showSessionManagerAgentTitles
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.showSessionManagerAgentTitlesCheckbox.state = value ? .on : .off
            }
            .store(in: &cancellables)

        settings.$showSessionManagerActivityIndicators
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.showSessionManagerActivityIndicatorsCheckbox.state = value ? .on : .off
                self?.updateSessionManagerPluginControlsState()
            }
            .store(in: &cancellables)

        settings.$animateSessionManagerActivity
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.animateSessionManagerActivityCheckbox.state = value ? .on : .off
            }
            .store(in: &cancellables)

        settings.$enableSessionManagerTerminalActions
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.enableSessionManagerTerminalActionsCheckbox.state = value ? .on : .off
                self?.updateSessionManagerPluginControlsState()
            }
            .store(in: &cancellables)

        settings.$showSessionManagerActionButton
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.showSessionManagerActionButtonCheckbox.state = value ? .on : .off
            }
            .store(in: &cancellables)
    }

    private func bindPinnedApps() {
        pinnedAppManager.$pinnedApps
            .receive(on: RunLoop.main)
            .sink { [weak self] pinnedApps in
                guard let self = self else {
                    return
                }

                let selectedBundleIdentifier = self.selectedPinnedApp?.bundleIdentifier
                self.launcherTableView.reloadData()

                if let selectedBundleIdentifier = selectedBundleIdentifier,
                   let selectedRow = pinnedApps.firstIndex(where: { $0.bundleIdentifier == selectedBundleIdentifier }) {
                    self.launcherTableView.selectRowIndexes(IndexSet(integer: selectedRow), byExtendingSelection: false)
                }

                self.updateRemoveButtonState()
            }
            .store(in: &cancellables)
    }

    private func bindBlacklist() {
        blacklistManager.$blacklistedBundleIDs
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.reloadBlacklistEntries()
            }
            .store(in: &cancellables)

        reloadBlacklistEntries()
    }

    private func makeFormView(rows: [NSView]) -> NSView {
        let container = NSView()
        let stackView = NSStackView(views: rows)
        stackView.orientation = .vertical
        stackView.alignment = .leading
        stackView.distribution = .fill
        stackView.spacing = 12
        stackView.translatesAutoresizingMaskIntoConstraints = false

        container.addSubview(stackView)
        stretchGroupBoxes(in: stackView)
        NSLayoutConstraint.activate([
            stackView.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20),
            stackView.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20),
            stackView.topAnchor.constraint(equalTo: container.topAnchor, constant: 20),
            stackView.bottomAnchor.constraint(lessThanOrEqualTo: container.bottomAnchor, constant: -20)
        ])

        return container
    }

    /// WinDock: like makeFormView, but inside a vertical scroll view for long tabs.
    private func makeScrollableFormView(rows: [NSView]) -> NSView {
        let stackView = NSStackView(views: rows)
        stackView.orientation = .vertical
        stackView.alignment = .leading
        stackView.distribution = .fill
        stackView.spacing = 12
        stackView.translatesAutoresizingMaskIntoConstraints = false

        stretchGroupBoxes(in: stackView)

        let documentView = SettingsFlippedView()
        documentView.translatesAutoresizingMaskIntoConstraints = false
        documentView.addSubview(stackView)

        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.documentView = documentView

        let clipView = scrollView.contentView
        NSLayoutConstraint.activate([
            documentView.leadingAnchor.constraint(equalTo: clipView.leadingAnchor),
            documentView.topAnchor.constraint(equalTo: clipView.topAnchor),
            documentView.widthAnchor.constraint(equalTo: clipView.widthAnchor),
            stackView.leadingAnchor.constraint(equalTo: documentView.leadingAnchor, constant: 20),
            stackView.trailingAnchor.constraint(equalTo: documentView.trailingAnchor, constant: -20),
            stackView.topAnchor.constraint(equalTo: documentView.topAnchor, constant: 20),
            stackView.bottomAnchor.constraint(equalTo: documentView.bottomAnchor, constant: -20)
        ])

        return scrollView
    }

    private func makeSystemTrayRows() -> [NSView] {
        var rows: [NSView] = []
        for (index, option) in systemTrayOptions.enumerated() {
            option.checkbox.tag = index
            option.checkbox.target = self
            option.checkbox.action = #selector(systemTrayOptionChanged(_:))
            option.checkbox.state = settings[keyPath: option.keyPath] ? .on : .off
            rows.append(makeCheckboxRow(option.checkbox))
        }
        rows.append(makeCheckboxRow(systemTrayToggleAllButton))
        systemTrayToggleAllButton.target = self
        systemTrayToggleAllButton.action = #selector(toggleAllSystemTrayIcons(_:))
        updateSystemTrayToggleAllButton()
        rows.append(makeDescriptionLabel("Shown left of the clock. Click an icon for its menu. Items that don't apply to this Mac (battery, eject) stay hidden automatically."))
        return rows
    }

    @objc
    private func systemTrayOptionChanged(_ sender: NSButton) {
        guard systemTrayOptions.indices.contains(sender.tag) else {
            return
        }
        settings[keyPath: systemTrayOptions[sender.tag].keyPath] = sender.state == .on
        updateSystemTrayToggleAllButton()
    }

    /// "Turn all off" while any tray icon is on, otherwise "Turn all on".
    @objc
    private func toggleAllSystemTrayIcons(_ sender: NSButton) {
        let anyOn = systemTrayOptions.contains { settings[keyPath: $0.keyPath] }
        for option in systemTrayOptions {
            settings[keyPath: option.keyPath] = !anyOn
            option.checkbox.state = anyOn ? .off : .on
        }
        updateSystemTrayToggleAllButton()
    }

    private func updateSystemTrayToggleAllButton() {
        let anyOn = systemTrayOptions.contains { settings[keyPath: $0.keyPath] }
        systemTrayToggleAllButton.title = anyOn ? "Turn All Off" : "Turn All On"
    }

    private func makeDesktopsWidgetRows() -> [NSView] {
        let widget = SpacesWidgetSettings.shared
        let show = NSButton(checkboxWithTitle: "Show the desktops widget", target: self, action: #selector(showDesktopsWidgetChanged(_:)))
        show.state = widget.showWidget ? .on : .off
        let foldIn = NSButton(checkboxWithTitle: "Fold in after switching desktop", target: self, action: #selector(desktopsFoldInChanged(_:)))
        foldIn.state = widget.collapseAfterUse ? .on : .off
        return [
            makeCheckboxRow(show),
            makeCheckboxRow(foldIn),
            WidgetTintRow(widget: .desktops),
            makeDescriptionLabel("One button for each desktop (Space) with the number of windows on it. Hover to see the windows, click to go there. Switching uses Ctrl + left and right arrow, so keep those shortcuts on in System Preferences > Keyboard > Shortcuts > Mission Control.")
        ]
    }

    @objc
    private func showDesktopsWidgetChanged(_ sender: NSButton) {
        SpacesWidgetSettings.shared.showWidget = sender.state == .on
    }

    @objc
    private func desktopsFoldInChanged(_ sender: NSButton) {
        SpacesWidgetSettings.shared.collapseAfterUse = sender.state == .on
    }

    private func makeGroup(_ title: String, subtitle: String? = nil, rows: [NSView], fillsWidth: Bool = false) -> NSView {
        SettingsGroupBox(title: title, subtitle: subtitle, rows: rows, fillsWidth: fillsWidth)
    }

    /// One box for everything that belongs to one widget: the parts are told apart by a small
    /// heading and a thin separator line instead of a box each.
    private func makeSectionedGroup(_ title: String, sections: [(title: String, rows: [NSView])]) -> NSView {
        var rows: [NSView] = []
        for (index, section) in sections.enumerated() {
            if index > 0 {
                rows.append(SettingsSectionSeparator())
            }
            let heading = NSTextField(labelWithString: section.title)
            heading.font = NSFont.systemFont(ofSize: 12, weight: .semibold)
            heading.textColor = .secondaryLabelColor
            rows.append(heading)
            rows.append(contentsOf: section.rows)
        }
        return SettingsGroupBox(title: title, rows: rows)
    }

    /// Fixed group boxes on top and one box with a table that takes all the remaining height.
    private func makeTableTab(groups: [NSView], tableGroup: NSView) -> NSView {
        let container = NSView()
        let stackView = NSStackView(views: groups + [tableGroup])
        stackView.orientation = .vertical
        stackView.alignment = .leading
        stackView.distribution = .fill
        stackView.spacing = 12
        stackView.translatesAutoresizingMaskIntoConstraints = false
        tableGroup.setContentHuggingPriority(NSLayoutConstraint.Priority(rawValue: 1), for: .vertical)
        container.addSubview(stackView)
        stretchGroupBoxes(in: stackView)
        NSLayoutConstraint.activate([
            stackView.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20),
            stackView.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20),
            stackView.topAnchor.constraint(equalTo: container.topAnchor, constant: 20),
            stackView.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -20)
        ])
        return container
    }

    /// Group boxes fill the form's width; other rows keep their natural width.
    private func stretchGroupBoxes(in stackView: NSStackView) {
        for view in stackView.arrangedSubviews where view is SettingsGroupBox {
            view.widthAnchor.constraint(equalTo: stackView.widthAnchor).isActive = true
        }
    }

    private func makeSectionHeader(_ title: String) -> NSView {
        let label = NSTextField(labelWithString: title)
        label.font = NSFont.boldSystemFont(ofSize: 13)
        return label
    }

    private func makeDescriptionLabel(_ text: String, width: CGFloat = 500) -> NSView {
        let label = NSTextField(wrappingLabelWithString: text)
        label.textColor = .secondaryLabelColor
        label.preferredMaxLayoutWidth = width
        return label
    }

    private func makeCheckboxRow(_ checkbox: NSButton) -> NSView {
        checkbox.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        let row = NSStackView(views: [checkbox])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.distribution = .fill
        return row
    }

    private func makeLabeledControlRow(
        label: String,
        control: NSControl,
        labelWidth: CGFloat = 160,
        controlWidth: CGFloat = 220
    ) -> NSView {
        let textLabel = NSTextField(labelWithString: label)
        textLabel.alignment = .left

        control.setContentHuggingPriority(.defaultLow, for: .horizontal)
        control.translatesAutoresizingMaskIntoConstraints = false
        control.widthAnchor.constraint(equalToConstant: controlWidth).isActive = true

        let row = NSStackView(views: [textLabel, control])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.distribution = .fill
        row.spacing = 12
        textLabel.widthAnchor.constraint(equalToConstant: labelWidth).isActive = true
        return row
    }

    /// WinDock: Export…/Import… buttons for moving the whole setup to another Mac.
    private func makeSettingsTransferRow() -> NSView {
        let exportButton = NSButton(title: "Export Settings…", target: self, action: #selector(exportSettings(_:)))
        let importButton = NSButton(title: "Import Settings…", target: self, action: #selector(importSettings(_:)))
        exportButton.toolTip = "Save all DeskBar settings, pinned apps and Quick Folders to a file"
        importButton.toolTip = "Load settings from a file exported on this or another Mac"
        let label = NSTextField(labelWithString: "Settings file")
        label.alignment = .left
        label.widthAnchor.constraint(equalToConstant: 160).isActive = true
        let row = NSStackView(views: [label, exportButton, importButton])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 12
        return row
    }

    @objc
    private func exportSettings(_ sender: Any?) {
        SettingsTransfer.export(from: window)
    }

    @objc
    private func importSettings(_ sender: Any?) {
        SettingsTransfer.importSettings(from: window)
    }

    private func makeButtonRow(_ button: NSButton) -> NSView {
        button.setContentHuggingPriority(.defaultHigh, for: .horizontal)

        let spacerLabel = NSTextField(labelWithString: "")
        spacerLabel.widthAnchor.constraint(equalToConstant: 160).isActive = true

        let row = NSStackView(views: [spacerLabel, button])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.distribution = .fill
        row.spacing = 12
        return row
    }

    private func makeLauncherView() -> NSView {
        showDownloadsStackCheckbox.target = self
        showDownloadsStackCheckbox.action = #selector(showDownloadsStackChanged(_:))
        showDownloadsStackCheckbox.state = settings.showDownloadsStack ? .on : .off

        let quickFoldersLabel = NSTextField(labelWithString: "Quick Folders")
        quickFoldersLabel.widthAnchor.constraint(equalToConstant: 160).isActive = true
        addQuickFolderButton.target = self
        addQuickFolderButton.action = #selector(addQuickFolder(_:))
        let quickFoldersRow = NSStackView(views: [quickFoldersLabel, addQuickFolderButton])
        quickFoldersRow.orientation = .horizontal
        quickFoldersRow.alignment = .centerY
        quickFoldersRow.spacing = 8

        removePinnedAppButton.isEnabled = false
        let buttonRow = NSStackView(views: [removePinnedAppButton])
        buttonRow.orientation = .horizontal
        buttonRow.alignment = .centerY

        launcherScrollView.setContentHuggingPriority(NSLayoutConstraint.Priority(rawValue: 1), for: .vertical)
        launcherScrollView.widthAnchor.constraint(equalToConstant: 600).isActive = true
        launcherScrollView.heightAnchor.constraint(greaterThanOrEqualToConstant: 140).isActive = true

        return makeTableTab(
            groups: [
                makeGroup("Downloads and folders", rows: [
                    makeCheckboxRow(showDownloadsStackCheckbox),
                    quickFoldersRow,
                    makeDescriptionLabel("A Quick Folder is a button in the launcher that opens a folder as a menu. The ones you make are listed in the table below, after the pinned apps, where you can edit or remove them.")
                ])
            ],
            tableGroup: makeGroup("Launcher icons", rows: [
                makeDescriptionLabel("The apps and Quick Folders in the launcher, in the order they have there. Right-click an app in the taskbar and choose Pin to Launcher. Drag an app to change its order; Quick Folders come after the apps.", width: 600),
                launcherScrollView,
                buttonRow
            ])
        )
    }

    @objc
    private func showDownloadsStackChanged(_ sender: NSButton) {
        settings.showDownloadsStack = sender.state == .on
    }

    private func reloadLauncherTable() {
        let selectedBundleIdentifier = selectedPinnedApp?.bundleIdentifier
        launcherTableView.reloadData()
        if let identifier = selectedBundleIdentifier,
           let row = pinnedAppManager.pinnedApps.firstIndex(where: { $0.bundleIdentifier == identifier }) {
            launcherTableView.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
        }
        updateRemoveButtonState()
    }

    private func presentQuickFolderEditor(_ folder: QuickFolder?) {
        guard let window = window else {
            return
        }
        let editor = QuickFolderEditor(folder: folder)
        activeQuickFolderEditor = editor
        editor.begin(on: window) { [weak self] result in
            guard let self = self else {
                return
            }
            self.activeQuickFolderEditor = nil
            guard let result = result else {
                return
            }
            if let index = self.settings.quickFolders.firstIndex(where: { $0.id == result.id }) {
                self.settings.quickFolders[index] = result
            } else {
                self.settings.quickFolders.append(result)
            }
            self.reloadLauncherTable()
        }
    }

    @objc
    private func addQuickFolder(_ sender: Any?) {
        presentQuickFolderEditor(nil)
    }

    @objc
    private func editQuickFolder(_ sender: NSButton) {
        guard let identifier = sender.identifier?.rawValue,
              let folder = settings.quickFolders.first(where: { $0.id == identifier }) else {
            return
        }
        presentQuickFolderEditor(folder)
    }

    @objc
    private func removeQuickFolder(_ sender: NSButton) {
        guard let identifier = sender.identifier?.rawValue else {
            return
        }
        settings.quickFolders.removeAll { $0.id == identifier }
    }

    private func makeBlacklistView() -> NSView {
        removeBlacklistButton.isEnabled = false
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let buttonRow = NSStackView(views: [removeBlacklistButton, spacer, addBlacklistButton])
        buttonRow.orientation = .horizontal
        buttonRow.alignment = .centerY
        buttonRow.distribution = .fill
        buttonRow.spacing = 8

        blacklistScrollView.setContentHuggingPriority(NSLayoutConstraint.Priority(rawValue: 1), for: .vertical)
        blacklistScrollView.heightAnchor.constraint(greaterThanOrEqualToConstant: 160).isActive = true

        return makeTableTab(
            groups: [],
            tableGroup: makeGroup("Hidden apps", rows: [
                makeDescriptionLabel("Hidden apps are excluded from the taskbar."),
                blacklistScrollView,
                buttonRow
            ], fillsWidth: true)
        )
    }

    private func makePlaceholderView(text: String) -> NSView {
        let container = NSView()
        let label = NSTextField(labelWithString: text)
        label.alignment = .center
        label.textColor = .secondaryLabelColor
        label.translatesAutoresizingMaskIntoConstraints = false

        container.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: container.centerYAnchor)
        ])

        return container
    }

    private func makeImageCell(identifier: NSUserInterfaceItemIdentifier, image: NSImage?) -> NSTableCellView {
        let cell = NSTableCellView()
        cell.identifier = identifier

        let imageView = NSImageView()
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.image = image
        imageView.translatesAutoresizingMaskIntoConstraints = false

        cell.addSubview(imageView)
        cell.imageView = imageView

        NSLayoutConstraint.activate([
            imageView.widthAnchor.constraint(equalToConstant: 20),
            imageView.heightAnchor.constraint(equalToConstant: 20),
            imageView.centerXAnchor.constraint(equalTo: cell.centerXAnchor),
            imageView.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
        ])

        return cell
    }

    /// One Quick Folder in the launcher table: icon, name, "Quick Folder" with its path, and
    /// Edit… and Remove buttons at the far right.
    private func makeQuickFolderCell(for folder: QuickFolder, column: NSTableColumn) -> NSView? {
        switch column.identifier {
        case LauncherColumn.icon:
            let icon = QuickFolderIcons.image(for: folder)
            icon.size = NSSize(width: 20, height: 20)
            return makeImageCell(identifier: LauncherColumn.icon, image: icon)
        case LauncherColumn.name:
            return makeTextCell(identifier: LauncherColumn.name, text: folder.name)
        case LauncherColumn.bundleIdentifier:
            let cell = makeTextCell(identifier: LauncherColumn.bundleIdentifier, text: "")
            let text = NSMutableAttributedString(
                string: "Quick Folder",
                attributes: [.font: NSFont.boldSystemFont(ofSize: 12), .foregroundColor: NSColor.labelColor]
            )
            let path = (folder.path as NSString).abbreviatingWithTildeInPath
            text.append(NSAttributedString(
                string: "   " + path,
                attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor]
            ))
            cell.textField?.attributedStringValue = text
            return cell
        case LauncherColumn.actions:
            let cell = NSTableCellView()
            cell.identifier = LauncherColumn.actions
            let editButton = NSButton(title: "Edit…", target: self, action: #selector(editQuickFolder(_:)))
            let removeButton = NSButton(title: "Remove", target: self, action: #selector(removeQuickFolder(_:)))
            for button in [editButton, removeButton] {
                button.bezelStyle = .rounded
                button.controlSize = .small
                button.font = NSFont.systemFont(ofSize: 11)
                button.identifier = NSUserInterfaceItemIdentifier(folder.id)
            }
            let stack = NSStackView(views: [editButton, removeButton])
            stack.orientation = .horizontal
            stack.spacing = 6
            stack.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(stack)
            NSLayoutConstraint.activate([
                stack.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -6),
                stack.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
            ])
            return cell
        default:
            return nil
        }
    }

    private func makeTextCell(identifier: NSUserInterfaceItemIdentifier, text: String) -> NSTableCellView {
        let cell = NSTableCellView()
        cell.identifier = identifier

        let textField = NSTextField(labelWithString: text)
        textField.lineBreakMode = .byTruncatingMiddle
        textField.translatesAutoresizingMaskIntoConstraints = false

        cell.addSubview(textField)
        cell.textField = textField

        NSLayoutConstraint.activate([
            textField.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 6),
            textField.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -6),
            textField.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
        ])

        return cell
    }

    private func makeAppCell(identifier: NSUserInterfaceItemIdentifier, entry: AppEntry) -> NSTableCellView {
        let cell = NSTableCellView()
        cell.identifier = identifier

        let imageView = NSImageView()
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.image = entry.icon
        imageView.translatesAutoresizingMaskIntoConstraints = false

        let textField = NSTextField(labelWithString: entry.displayName)
        textField.lineBreakMode = .byTruncatingTail
        textField.translatesAutoresizingMaskIntoConstraints = false

        cell.addSubview(imageView)
        cell.addSubview(textField)
        cell.imageView = imageView
        cell.textField = textField

        NSLayoutConstraint.activate([
            imageView.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 6),
            imageView.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            imageView.widthAnchor.constraint(equalToConstant: 20),
            imageView.heightAnchor.constraint(equalToConstant: 20),

            textField.leadingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 8),
            textField.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -6),
            textField.centerYAnchor.constraint(equalTo: cell.centerYAnchor)
        ])

        return cell
    }

    private var selectedPinnedApp: PinnedApp? {
        let selectedRow = launcherTableView.selectedRow
        guard pinnedAppManager.pinnedApps.indices.contains(selectedRow) else {
            return nil
        }

        return pinnedAppManager.pinnedApps[selectedRow]
    }

    private func updateRemoveButtonState() {
        removePinnedAppButton.isEnabled = selectedPinnedApp != nil
    }

    private func updateBlacklistButtonState() {
        let selectedRow = blacklistTableView.selectedRow
        removeBlacklistButton.isEnabled = blacklistEntries.indices.contains(selectedRow)
    }

    private func updateWidgetControlsState() {
        let isEnabled = settings.showSystemResourceWidget
        systemResourceWidgetLocationPopupButton.isEnabled = isEnabled
        // Display pinning only applies to the taskbar; the menu bar item follows macOS.
        systemResourceWidgetDisplayPopupButton.isEnabled = settings.showsSystemResourceWidgetInTaskbar
        showSystemResourceMemoryMetricCheckbox.isEnabled = isEnabled
        showSystemResourceCPUMetricCheckbox.isEnabled = isEnabled
        showSystemResourceGPUMetricCheckbox.isEnabled = isEnabled
        showSystemResourceNetworkMetricCheckbox.isEnabled = isEnabled
        systemResourceCollapseAfterUseCheckbox.isEnabled = isEnabled

        let isSMWidgetEnabled = settings.enableSessionManagerPlugin && settings.showSessionManagerWidget
        showSessionManagerWidgetCheckbox.isEnabled = settings.enableSessionManagerPlugin
        sessionManagerWidgetDisplayPopupButton.isEnabled = isSMWidgetEnabled
    }

    private func updateSessionManagerPluginControlsState() {
        let isPluginEnabled = settings.enableSessionManagerPlugin
        showSessionManagerAgentTitlesCheckbox.isEnabled = isPluginEnabled
        showSessionManagerActivityIndicatorsCheckbox.isEnabled = isPluginEnabled
        animateSessionManagerActivityCheckbox.isEnabled = isPluginEnabled && settings.showSessionManagerActivityIndicators
        enableSessionManagerTerminalActionsCheckbox.isEnabled = isPluginEnabled
        showSessionManagerActionButtonCheckbox.isEnabled = isPluginEnabled && settings.enableSessionManagerTerminalActions
    }

    private func updateWidgetDisplayPopupSelection() {
        configureWidgetDisplayPopupButton()

        let selectedDisplayID = settings.systemResourceWidgetPinnedDisplayID
        let selectedIndex = widgetDisplayOptions.firstIndex { option in
            option == selectedDisplayID
        } ?? 0

        systemResourceWidgetDisplayPopupButton.selectItem(at: selectedIndex)
        updateWidgetControlsState()
    }

    private func updateSessionManagerWidgetDisplayPopupSelection() {
        configureSessionManagerWidgetDisplayPopupButton()

        let selectedDisplayID = settings.sessionManagerWidgetPinnedDisplayID
        let selectedIndex = sessionManagerWidgetDisplayOptions.firstIndex { option in
            option == selectedDisplayID
        } ?? 0

        sessionManagerWidgetDisplayPopupButton.selectItem(at: selectedIndex)
        updateWidgetControlsState()
    }

    private func reloadBlacklistEntries() {
        blacklistEntries = blacklistManager.blacklistedBundleIDs
            .map(resolveAppEntry(bundleIdentifier:))
            .sorted { lhs, rhs in
                let nameComparison = lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName)
                if nameComparison != .orderedSame {
                    return nameComparison == .orderedAscending
                }

                return lhs.bundleIdentifier.localizedCaseInsensitiveCompare(rhs.bundleIdentifier) == .orderedAscending
            }

        blacklistTableView.reloadData()

        if blacklistEntries.isEmpty {
            blacklistTableView.deselectAll(nil)
        } else if !blacklistEntries.indices.contains(blacklistTableView.selectedRow) {
            blacklistTableView.selectRowIndexes(IndexSet(integer: blacklistEntries.count - 1), byExtendingSelection: false)
        }

        updateBlacklistButtonState()
    }

    private func resolveAppEntry(bundleIdentifier: String) -> AppEntry {
        if let application = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == bundleIdentifier }) {
            return AppEntry(
                displayName: application.localizedName ?? bundleIdentifier,
                bundleIdentifier: bundleIdentifier,
                icon: application.icon
            )
        }

        if let applicationURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) {
            let bundle = Bundle(url: applicationURL)
            let displayName = (bundle?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                ?? (bundle?.object(forInfoDictionaryKey: kCFBundleNameKey as String) as? String)
                ?? FileManager.default.displayName(atPath: applicationURL.path)

            return AppEntry(
                displayName: displayName,
                bundleIdentifier: bundleIdentifier,
                icon: NSWorkspace.shared.icon(forFile: applicationURL.path)
            )
        }

        return AppEntry(
            displayName: bundleIdentifier,
            bundleIdentifier: bundleIdentifier,
            icon: nil
        )
    }

    private func runningAppEntries() -> [AppEntry] {
        let applicationsByBundleIdentifier = Dictionary(
            NSWorkspace.shared.runningApplications
                .filter { $0.activationPolicy == .regular }
                .compactMap { application -> (String, NSRunningApplication)? in
                    guard let bundleIdentifier = application.bundleIdentifier else {
                        return nil
                    }

                    return (bundleIdentifier, application)
                },
            uniquingKeysWith: { existing, _ in existing }
        )

        return applicationsByBundleIdentifier.values
            .filter { application in
                guard let bundleIdentifier = application.bundleIdentifier else {
                    return false
                }

                return !blacklistManager.isBlacklisted(bundleIdentifier: bundleIdentifier)
            }
            .map { application in
                AppEntry(
                    displayName: application.localizedName ?? application.bundleIdentifier ?? "",
                    bundleIdentifier: application.bundleIdentifier ?? "",
                    icon: application.icon
                )
            }
            .sorted { lhs, rhs in
                let nameComparison = lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName)
                if nameComparison != .orderedSame {
                    return nameComparison == .orderedAscending
                }

                return lhs.bundleIdentifier.localizedCaseInsensitiveCompare(rhs.bundleIdentifier) == .orderedAscending
            }
    }

    private func showRunningAppsSelection(entries: [AppEntry]) {
        let alert = NSAlert()
        alert.messageText = "Add App to Blacklist"
        alert.informativeText = "Select a currently running app to hide from the taskbar."
        alert.addButton(withTitle: "Add")
        alert.addButton(withTitle: "Cancel")

        let tableView = NSTableView()
        tableView.delegate = self
        tableView.dataSource = self
        tableView.identifier = NSUserInterfaceItemIdentifier("runningAppsTable")
        tableView.rowHeight = 36
        tableView.usesAlternatingRowBackgroundColors = true
        tableView.allowsEmptySelection = false

        let appColumn = NSTableColumn(identifier: BlacklistColumn.app)
        appColumn.title = "App"
        appColumn.width = 220

        let bundleIdentifierColumn = NSTableColumn(identifier: BlacklistColumn.bundleIdentifier)
        bundleIdentifierColumn.title = "Bundle ID"
        bundleIdentifierColumn.width = 250

        tableView.addTableColumn(appColumn)
        tableView.addTableColumn(bundleIdentifierColumn)

        addSheetEntries = entries

        let scrollView = NSScrollView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.borderType = .bezelBorder
        scrollView.hasVerticalScroller = true
        scrollView.documentView = tableView

        let accessoryView = NSView(frame: NSRect(x: 0, y: 0, width: 500, height: 220))
        accessoryView.addSubview(scrollView)

        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: accessoryView.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: accessoryView.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: accessoryView.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: accessoryView.bottomAnchor)
        ])

        alert.accessoryView = accessoryView
        tableView.reloadData()
        if !entries.isEmpty {
            tableView.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
        }

        if alert.runModal() == .alertFirstButtonReturn, entries.indices.contains(tableView.selectedRow) {
            blacklistManager.add(bundleIdentifier: entries[tableView.selectedRow].bundleIdentifier)
        }
    }

    @objc
    private func startAtLoginChanged(_ sender: NSButton) {
        settings.startAtLogin = sender.state == .on
    }

    private func refreshDesktopIconsButton() {
        desktopIconsButton.title = DesktopIcons.iconsAreShown ? "Hide desktop icons" : "Show desktop icons"
    }

    @objc
    private func desktopIconsClicked(_ sender: NSButton) {
        DesktopIcons.toggle()
        sender.isEnabled = false
        // Finder needs a moment to restart; then read the real state again.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.desktopIconsButton.isEnabled = true
            self?.refreshDesktopIconsButton()
        }
    }

    @objc
    private func menuBarModeChanged(_ sender: NSPopUpButton) {
        settings.autoHideMenuBar = sender.indexOfSelectedItem == 1
    }

    @objc
    private func dockModeChanged(_ sender: NSPopUpButton) {
        switch sender.indexOfSelectedItem {
        case 1:
            settings.dockMode = .autoHide
        case 2:
            settings.dockMode = .hidden
        default:
            settings.dockMode = .independent
        }
    }

    @objc
    private func taskbarHeightChanged(_ sender: NSSlider) {
        settings.taskbarHeight = CGFloat(sender.doubleValue)
    }

    private func updateClockControls() {
        let isClockShown = settings.showClock
        showClockCheckbox.state = isClockShown ? .on : .off
        clockShowDateCheckbox.state = settings.clockShowDate ? .on : .off
        clockTimeFormatPopupButton.isEnabled = isClockShown
        clockFontPopupButton.isEnabled = isClockShown
        clockFontSizeSlider.isEnabled = isClockShown
        clockShowDateCheckbox.isEnabled = isClockShown
        clockDateFormatPopupButton.isEnabled = isClockShown && settings.clockShowDate
    }

    // MARK: WinDock shortcuts

    private func makeShortcutRows() -> [NSView] {
        var rows: [NSView] = []
        for target in ClickTarget.allCases {
            var groupRows: [NSView] = []
            let actions = TaskbarClickActions.actions(for: target)
            for button in TaskbarClickActions.buttons(for: target) {
                let popup = NSPopUpButton()
                popup.addItems(withTitles: actions.map {
                    TaskbarClickActions.title(for: $0, target: target, button: button)
                })
                let key = "\(target.rawValue).\(button.rawValue)"
                popup.identifier = NSUserInterfaceItemIdentifier(key)
                popup.target = self
                popup.action = #selector(shortcutChanged(_:))
                shortcutPopupButtons[key] = popup
                groupRows.append(makeLabeledControlRow(
                    label: TaskbarClickActions.title(for: button),
                    control: popup,
                    labelWidth: 110,
                    controlWidth: 330
                ))
            }
            rows.append(makeGroup(
                TaskbarClickActions.title(for: target),
                subtitle: TaskbarClickActions.locationHint(for: target),
                rows: groupRows
            ))
        }
        rows.append(makeGroup(
            "Taskbar menu",
            subtitle: "The menu you get when you right-click a free spot on the taskbar",
            rows: [
                makeDescriptionLabel("Build your own menu. Each entry has a name and an action from the same list as the shortcuts above, for example the name \"Log off\" with the action Log out. This menu is shown when Empty area → Right is set to Default."),
                TaskbarMenuEditorView(settings: settings)
            ]
        ))
        rows.append(makeDescriptionLabel("\"Default\" keeps DeskBar's built-in behaviour. \"Maximize / restore\" fills the screen above the taskbar; do it again to restore the window. Lock screen and Spotlight use the standard macOS keyboard shortcuts."))
        return rows
    }

    private func shortcutTargetAndButton(for key: String) -> (ClickTarget, ClickButton)? {
        let parts = key.split(separator: ".").map(String.init)
        guard parts.count == 2,
              let target = ClickTarget(rawValue: parts[0]),
              let button = ClickButton(rawValue: parts[1]) else {
            return nil
        }
        return (target, button)
    }

    private func updateShortcutPopupButtons() {
        for (key, popup) in shortcutPopupButtons {
            guard let pair = shortcutTargetAndButton(for: key),
                  let index = TaskbarClickActions.actions(for: pair.0).firstIndex(of: settings.clickAction(pair.0, pair.1)) else {
                continue
            }
            popup.selectItem(at: index)
        }
    }

    @objc
    private func shortcutChanged(_ sender: NSPopUpButton) {
        guard let key = sender.identifier?.rawValue,
              let pair = shortcutTargetAndButton(for: key) else {
            return
        }
        let (target, button) = pair
        let actions = TaskbarClickActions.actions(for: target)
        guard actions.indices.contains(sender.indexOfSelectedItem) else {
            return
        }
        settings.setClickAction(actions[sender.indexOfSelectedItem], for: target, button)
    }

    @objc
    private func showDesktopButtonChanged(_ sender: NSButton) {
        settings.showDesktopButton = sender.state == .on
    }

    @objc
    private func desktopButtonIconChanged(_ sender: NSPopUpButton) {
        let icons = DesktopButtonIcon.allCases
        guard icons.indices.contains(sender.indexOfSelectedItem) else {
            return
        }
        settings.desktopButtonIcon = icons[sender.indexOfSelectedItem]
    }

    @objc
    private func showClockChanged(_ sender: NSButton) {
        settings.showClock = sender.state == .on
    }

    @objc
    private func clockTimeFormatChanged(_ sender: NSPopUpButton) {
        let formats = ClockTimeFormat.allCases
        guard formats.indices.contains(sender.indexOfSelectedItem) else {
            return
        }
        settings.clockTimeFormat = formats[sender.indexOfSelectedItem]
    }

    @objc
    private func clockFontChanged(_ sender: NSPopUpButton) {
        let fonts = ClockFont.allCases
        guard fonts.indices.contains(sender.indexOfSelectedItem) else {
            return
        }
        settings.clockFont = fonts[sender.indexOfSelectedItem]
    }

    @objc
    private func clockFontSizeChanged(_ sender: NSSlider) {
        settings.clockFontSize = CGFloat(sender.doubleValue.rounded())
    }

    @objc
    private func clockShowDateChanged(_ sender: NSButton) {
        settings.clockShowDate = sender.state == .on
    }

    @objc
    private func clockDateFormatChanged(_ sender: NSPopUpButton) {
        let formats = ClockDateFormat.allCases
        guard formats.indices.contains(sender.indexOfSelectedItem) else {
            return
        }
        settings.clockDateFormat = formats[sender.indexOfSelectedItem]
    }

    @objc
    private func showStartButtonChanged(_ sender: NSButton) {
        settings.showStartButton = sender.state == .on
    }

    @objc
    private func startButtonIconChanged(_ sender: NSPopUpButton) {
        let icons = StartButtonIcon.allCases
        guard icons.indices.contains(sender.indexOfSelectedItem) else {
            return
        }
        let icon = icons[sender.indexOfSelectedItem]
        if icon == .custom {
            // Picking "Custom image…" asks for the file; cancelling keeps the old icon.
            if !pickStartButtonImage(), let index = icons.firstIndex(of: settings.startButtonIcon) {
                sender.selectItem(at: index)
            }
            return
        }
        settings.startButtonIcon = icon
    }

    @objc
    private func chooseStartButtonImage(_ sender: Any?) {
        _ = pickStartButtonImage()
    }

    /// Shows an open panel for the Start button image. Returns true when one was chosen.
    private func pickStartButtonImage() -> Bool {
        let panel = NSOpenPanel()
        panel.title = "Choose a Start button image"
        panel.allowedFileTypes = ["png", "jpg", "jpeg", "icns", "tif", "tiff", "pdf", "gif", "heic"]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url, NSImage(contentsOf: url) != nil else {
            return false
        }
        settings.startButtonCustomIconPath = url.path
        settings.startButtonIcon = .custom
        return true
    }

    @objc
    private func startButtonActionChanged(_ sender: NSPopUpButton) {
        let actions = StartButtonAction.allCases
        guard actions.indices.contains(sender.indexOfSelectedItem) else {
            return
        }
        settings.startButtonAction = actions[sender.indexOfSelectedItem]
    }

    private static func hoverDelayTitle(_ delay: TimeInterval) -> String {
        if delay <= 0 {
            return "Instant"
        }
        let text = delay == delay.rounded() ? String(format: "%.0f", delay) : String(format: "%g", delay)
        return "\(text) s"
    }

    @objc
    private func hoverSettingChanged(_ sender: Any?) {
        settings.hoverEnabled = hoverEnabledCheckbox.state == .on
        let delays = TaskbarSettings.hoverDelayChoices
        if delays.indices.contains(hoverDelayPopupButton.indexOfSelectedItem) {
            settings.hoverDelay = delays[hoverDelayPopupButton.indexOfSelectedItem]
        }
        let contents = HoverContent.allCases
        if contents.indices.contains(hoverContentPopupButton.indexOfSelectedItem) {
            settings.hoverContent = contents[hoverContentPopupButton.indexOfSelectedItem]
        }
        settings.hoverFades = hoverAnimationPopupButton.indexOfSelectedItem == 0
        settings.hoverShowsAllWindows = hoverShowsAllWindowsCheckbox.state == .on
        settings.hoverPeek = hoverPeekCheckbox.state == .on
        settings.hoverMediaControls = hoverMediaControlsCheckbox.state == .on
        settings.hoverHighlight = hoverHighlightCheckbox.state == .on
        settings.hoverShowsNames = hoverShowsNamesCheckbox.state == .on
    }

    private func updateHoverControls() {
        // The publishers fire before the new value is stored; read it on the next pass.
        DispatchQueue.main.async { [weak self] in
            guard let self = self else {
                return
            }
            let settings = self.settings
            self.hoverEnabledCheckbox.state = settings.hoverEnabled ? .on : .off
            let delays = TaskbarSettings.hoverDelayChoices
            let nearest = delays.indices.min { abs(delays[$0] - settings.hoverDelay) < abs(delays[$1] - settings.hoverDelay) } ?? 2
            self.hoverDelayPopupButton.selectItem(at: nearest)
            self.hoverContentPopupButton.selectItem(at: HoverContent.allCases.firstIndex(of: settings.hoverContent) ?? 0)
            self.hoverAnimationPopupButton.selectItem(at: settings.hoverFades ? 0 : 1)
            self.hoverShowsAllWindowsCheckbox.state = settings.hoverShowsAllWindows ? .on : .off
            self.hoverPeekCheckbox.state = settings.hoverPeek ? .on : .off
            self.hoverMediaControlsCheckbox.state = settings.hoverMediaControls ? .on : .off
            self.hoverHighlightCheckbox.state = settings.hoverHighlight ? .on : .off
            self.hoverShowsNamesCheckbox.state = settings.hoverShowsNames ? .on : .off

            let enabled = settings.hoverEnabled
            let showsImage = settings.hoverContent.showsImage
            self.hoverDelayPopupButton.isEnabled = enabled || settings.hoverShowsNames
            self.hoverContentPopupButton.isEnabled = enabled
            self.hoverAnimationPopupButton.isEnabled = enabled
            self.thumbnailSizeSlider.isEnabled = enabled && showsImage
            self.hoverShowsAllWindowsCheckbox.isEnabled = enabled
            self.hoverPeekCheckbox.isEnabled = enabled
            self.hoverMediaControlsCheckbox.isEnabled = enabled
        }
    }

    @objc
    private func taskButtonStyleChanged(_ sender: NSPopUpButton) {
        let styles = TaskButtonStyle.allCases
        guard styles.indices.contains(sender.indexOfSelectedItem) else {
            return
        }
        settings.taskButtonStyle = styles[sender.indexOfSelectedItem]
    }

    @objc
    private func useAccentColorChanged(_ sender: NSButton) {
        settings.setUsesAccentColor(sender.state == .on)
    }

    @objc
    private func themeStyleChanged(_ sender: NSPopUpButton) {
        guard themeStyleOptions.indices.contains(sender.indexOfSelectedItem) else {
            return
        }
        settings.themeStyle = themeStyleOptions[sender.indexOfSelectedItem].0
    }

    @objc
    private func layoutModeChanged(_ sender: NSPopUpButton) {
        switch sender.indexOfSelectedItem {
        case 3:
            settings.layoutMode = .compactGlass
        case 2:
            settings.layoutMode = .compact
        case 1:
            settings.layoutMode = .fullWidthGlass
        default:
            settings.layoutMode = .fullWidth
        }
    }

    @objc
    private func taskIconSizeChanged(_ sender: NSSlider) {
        settings.taskIconSize = CGFloat(sender.doubleValue.rounded())
    }

    @objc
    private func titleFontSizeChanged(_ sender: NSSlider) {
        settings.titleFontSize = CGFloat(sender.doubleValue)
    }

    @objc
    private func dynamicTaskResizeChanged(_ sender: NSButton) {
        settings.dynamicTaskResize = sender.state == .on
    }

    @objc
    private func maxTaskWidthChanged(_ sender: NSSlider) {
        settings.maxTaskWidth = CGFloat(sender.doubleValue)
    }

    @objc
    private func showTitlesChanged(_ sender: NSButton) {
        settings.showTitles = sender.state == .on
    }

    @objc
    private func thumbnailSizeChanged(_ sender: NSSlider) {
        settings.thumbnailSize = CGFloat(sender.doubleValue)
    }

    @objc
    private func resetAppearanceSliders(_ sender: NSButton) {
        settings.resetAppearanceSlidersToDefaults()
    }

    @objc
    private func hoverDelayChanged(_ sender: NSSlider) {
        settings.hoverDelay = sender.doubleValue / 1000
    }

    @objc
    private func showAppTrayChanged(_ sender: NSButton) {
        settings.showAppTray = sender.state == .on
    }

    @objc
    private func enableTrayIconHidingChanged(_ sender: NSButton) {
        settings.enableTrayIconHiding = sender.state == .on
    }

    @objc
    private func showAllHiddenTrayApps(_ sender: NSButton) {
        settings.showAllTrayApps()
    }

    @objc
    private func groupingModeChanged(_ sender: NSPopUpButton) {
        switch sender.indexOfSelectedItem {
        case 2:
            settings.groupingMode = .always
        case 1:
            settings.groupingMode = .automatic
        default:
            settings.groupingMode = .never
        }
    }

    @objc
    private func dragReorderChanged(_ sender: NSButton) {
        settings.dragReorder = sender.state == .on
    }

    @objc
    private func sizePresetChanged(_ sender: NSSegmentedControl) {
        guard let preset = TaskbarSizePreset(rawValue: sender.selectedSegment) else {
            return
        }
        settings.applySizePreset(preset)
    }

    private func updateSizePresetControl() {
        // The publishers fire before the new value is stored; read it on the next pass.
        DispatchQueue.main.async { [weak self] in
            guard let self = self else {
                return
            }
            if let preset = self.settings.currentSizePreset {
                self.sizePresetControl.selectedSegment = preset.rawValue
            } else {
                self.sizePresetControl.selectedSegment = -1
            }
        }
    }

    @objc
    private func activeClickModeChanged(_ sender: NSSegmentedControl) {
        let action: TaskbarClickAction = sender.selectedSegment == 1 ? .activateOrHide : .defaultBehavior
        settings.setClickAction(action, for: .windowButton, .left)
    }

    /// Minimize when the left click activates/minimizes, Hide for "Activate / hide", and
    /// neither when another action is chosen in Shortcuts.
    private func updateActiveClickModeControl() {
        switch settings.clickAction(.windowButton, .left) {
        case .defaultBehavior, .activateOrMinimize:
            activeClickModeControl.selectedSegment = 0
        case .activateOrHide:
            activeClickModeControl.selectedSegment = 1
        default:
            activeClickModeControl.selectedSegment = -1
        }
    }

    @objc
    private func showZoneSeparatorsChanged(_ sender: NSButton) {
        settings.showZoneSeparators = sender.state == .on
    }

    @objc
    private func showOverFullscreenAppsChanged(_ sender: NSButton) {
        settings.showOverFullScreenApps = sender.state == .on
    }

    @objc
    private func showOnAllMonitorsChanged(_ sender: NSButton) {
        settings.showOnAllMonitors = sender.state == .on
    }

    @objc
    private func flashAttentionIndicatorsChanged(_ sender: NSButton) {
        settings.flashAttentionIndicators = sender.state == .on
    }

    @objc
    private func showProgressIndicatorsChanged(_ sender: NSButton) {
        settings.showProgressIndicators = sender.state == .on
    }

    @objc
    private func enableActivityModeChanged(_ sender: NSButton) {
        settings.enableActivityMode = sender.state == .on
    }

    @objc
    private func showSystemResourceWidgetChanged(_ sender: NSButton) {
        settings.showSystemResourceWidget = sender.state == .on
    }

    @objc
    private func showSystemResourceMemoryMetricChanged(_ sender: NSButton) {
        settings.showSystemResourceMemoryMetric = sender.state == .on
    }

    @objc
    private func showSystemResourceCPUMetricChanged(_ sender: NSButton) {
        settings.showSystemResourceCPUMetric = sender.state == .on
    }

    @objc
    private func showSystemResourceGPUMetricChanged(_ sender: NSButton) {
        settings.showSystemResourceGPUMetric = sender.state == .on
    }

    @objc
    private func systemResourceCollapseAfterUseChanged(_ sender: NSButton) {
        settings.systemResourceWidgetCollapseAfterUse = sender.state == .on
    }

    @objc
    private func showSystemResourceNetworkMetricChanged(_ sender: NSButton) {
        settings.showSystemResourceNetworkMetric = sender.state == .on
    }

    @objc
    private func systemResourceWidgetLocationChanged(_ sender: NSPopUpButton) {
        settings.systemResourceWidgetLocation = sender.indexOfSelectedItem == 1 ? .menuBar : .taskbar
    }

    @objc
    private func systemResourceWidgetDisplayChanged(_ sender: NSPopUpButton) {
        guard widgetDisplayOptions.indices.contains(sender.indexOfSelectedItem) else {
            settings.systemResourceWidgetPinnedDisplayID = nil
            return
        }

        settings.systemResourceWidgetPinnedDisplayID = widgetDisplayOptions[sender.indexOfSelectedItem]
    }

    @objc
    private func showSessionManagerWidgetChanged(_ sender: NSButton) {
        settings.showSessionManagerWidget = sender.state == .on
    }

    @objc
    private func sessionManagerWidgetDisplayChanged(_ sender: NSPopUpButton) {
        guard sessionManagerWidgetDisplayOptions.indices.contains(sender.indexOfSelectedItem) else {
            settings.sessionManagerWidgetPinnedDisplayID = nil
            return
        }

        settings.sessionManagerWidgetPinnedDisplayID = sessionManagerWidgetDisplayOptions[sender.indexOfSelectedItem]
    }

    @objc
    private func enableWindowSwitcherChanged(_ sender: NSButton) {
        settings.enableWindowSwitcher = sender.state == .on
    }

    @objc
    private func enableBareCommandLauncherChanged(_ sender: NSButton) {
        settings.enableBareCommandLauncher = sender.state == .on
    }

    @objc
    private func appsLauncherShortcutChanged(_ sender: NSPopUpButton) {
        switch sender.indexOfSelectedItem {
        case 3:
            settings.appsLauncherShortcut = .commandTap
        case 2:
            settings.appsLauncherShortcut = .controlOptionSpace
        case 1:
            settings.appsLauncherShortcut = .optionSpace
        default:
            settings.appsLauncherShortcut = .controlOptionReturn
        }
    }

    @objc
    private func enableSessionManagerPluginChanged(_ sender: NSButton) {
        settings.enableSessionManagerPlugin = sender.state == .on
    }

    @objc
    private func showSessionManagerAgentTitlesChanged(_ sender: NSButton) {
        settings.showSessionManagerAgentTitles = sender.state == .on
    }

    @objc
    private func showSessionManagerActivityIndicatorsChanged(_ sender: NSButton) {
        settings.showSessionManagerActivityIndicators = sender.state == .on
    }

    @objc
    private func animateSessionManagerActivityChanged(_ sender: NSButton) {
        settings.animateSessionManagerActivity = sender.state == .on
    }

    @objc
    private func enableSessionManagerTerminalActionsChanged(_ sender: NSButton) {
        settings.enableSessionManagerTerminalActions = sender.state == .on
    }

    @objc
    private func showSessionManagerActionButtonChanged(_ sender: NSButton) {
        settings.showSessionManagerActionButton = sender.state == .on
    }

    @objc
    private func removePinnedApp(_ sender: NSButton) {
        guard let pinnedApp = selectedPinnedApp else {
            return
        }

        pinnedAppManager.unpin(bundleIdentifier: pinnedApp.bundleIdentifier)
    }

    @objc
    private func removeBlacklistEntry(_ sender: NSButton) {
        let selectedRow = blacklistTableView.selectedRow
        guard blacklistEntries.indices.contains(selectedRow) else {
            return
        }

        blacklistManager.remove(bundleIdentifier: blacklistEntries[selectedRow].bundleIdentifier)
    }

    @objc
    private func showAddBlacklistSheet(_ sender: NSButton) {
        let entries = runningAppEntries()
        guard !entries.isEmpty else {
            let alert = NSAlert()
            alert.messageText = "No Running Apps"
            alert.informativeText = "There are no currently running apps available to blacklist."
            alert.runModal()
            return
        }

        showRunningAppsSelection(entries: entries)
    }
}

extension SettingsView: NSTableViewDataSource, NSTableViewDelegate {
    func numberOfRows(in tableView: NSTableView) -> Int {
        if tableView === launcherTableView {
            return pinnedAppManager.pinnedApps.count + settings.quickFolders.count
        }

        if tableView === blacklistTableView || tableView.identifier?.rawValue == "runningAppsTable" {
            return tableView === blacklistTableView ? blacklistEntries.count : addSheetEntries.count
        }

        return 0
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard let tableColumn = tableColumn else {
            return nil
        }

        if tableView === launcherTableView {
            // Pinned apps first, then the Quick Folders, as in the launcher.
            let quickFolderIndex = row - pinnedAppManager.pinnedApps.count
            if quickFolderIndex >= 0 {
                guard settings.quickFolders.indices.contains(quickFolderIndex) else {
                    return nil
                }
                return makeQuickFolderCell(for: settings.quickFolders[quickFolderIndex], column: tableColumn)
            }
            guard pinnedAppManager.pinnedApps.indices.contains(row) else {
                return nil
            }

            let pinnedApp = pinnedAppManager.pinnedApps[row]

            switch tableColumn.identifier {
            case LauncherColumn.icon:
                return makeImageCell(identifier: LauncherColumn.icon, image: pinnedApp.icon)
            case LauncherColumn.name:
                return makeTextCell(identifier: LauncherColumn.name, text: pinnedApp.name)
            case LauncherColumn.bundleIdentifier:
                return makeTextCell(identifier: LauncherColumn.bundleIdentifier, text: pinnedApp.bundleIdentifier)
            case LauncherColumn.actions:
                return NSView()
            default:
                return nil
            }
        }

        let entries = tableView === blacklistTableView ? blacklistEntries : addSheetEntries
        guard entries.indices.contains(row) else {
            return nil
        }

        let entry = entries[row]

        switch tableColumn.identifier {
        case BlacklistColumn.app:
            return makeAppCell(identifier: BlacklistColumn.app, entry: entry)
        case BlacklistColumn.bundleIdentifier:
            return makeTextCell(identifier: BlacklistColumn.bundleIdentifier, text: entry.bundleIdentifier)
        default:
            return nil
        }
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        guard let tableView = notification.object as? NSTableView else {
            return
        }

        if tableView === launcherTableView {
            updateRemoveButtonState()
            return
        }

        if tableView === blacklistTableView {
            updateBlacklistButtonState()
        }
    }

    func tableView(_ tableView: NSTableView, pasteboardWriterForRow row: Int) -> (NSPasteboardWriting)? {
        guard tableView === launcherTableView, row < pinnedAppManager.pinnedApps.count else {
            return nil
        }

        let item = NSPasteboardItem()
        item.setString(String(row), forType: Self.launcherPasteboardType)
        return item
    }

    func tableView(
        _ tableView: NSTableView,
        validateDrop info: NSDraggingInfo,
        proposedRow row: Int,
        proposedDropOperation dropOperation: NSTableView.DropOperation
    ) -> NSDragOperation {
        guard tableView === launcherTableView else {
            return []
        }

        guard info.draggingSource as AnyObject? === tableView else {
            return []
        }

        // Apps can only be dropped among the apps, above the Quick Folders.
        tableView.setDropRow(min(row, pinnedAppManager.pinnedApps.count), dropOperation: .above)
        return .move
    }

    func tableView(
        _ tableView: NSTableView,
        acceptDrop info: NSDraggingInfo,
        row: Int,
        dropOperation: NSTableView.DropOperation
    ) -> Bool {
        guard tableView === launcherTableView else {
            return false
        }

        guard let pasteboardItem = info.draggingPasteboard.pasteboardItems?.first,
              let sourceRowString = pasteboardItem.string(forType: Self.launcherPasteboardType),
              let sourceRow = Int(sourceRowString) else {
            return false
        }

        guard sourceRow < pinnedAppManager.pinnedApps.count else {
            return false
        }
        let row = min(row, pinnedAppManager.pinnedApps.count)
        let destinationRow = sourceRow < row ? row - 1 : row
        pinnedAppManager.reorder(from: sourceRow, to: destinationRow)

        let selectedRow = min(max(destinationRow, 0), max(pinnedAppManager.pinnedApps.count - 1, 0))
        if pinnedAppManager.pinnedApps.indices.contains(selectedRow) {
            tableView.selectRowIndexes(IndexSet(integer: selectedRow), byExtendingSelection: false)
        }

        return true
    }
}

/// Top-down coordinates so a scrolled settings form starts at the top.
/// WinDock: a rounded box with a light background that groups related settings
/// (one per widget / click target). Stretched to the form's width.
private final class SettingsGroupBox: NSBox {
    init(title: String, subtitle: String? = nil, rows: [NSView], fillsWidth: Bool = false) {
        super.init(frame: .zero)
        boxType = .custom
        titlePosition = .noTitle
        cornerRadius = 8
        borderWidth = 1
        borderColor = NSColor.separatorColor
        fillColor = NSColor(name: nil) { appearance in
            if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
                return NSColor(white: 1, alpha: 0.05)
            }
            return NSColor(white: 1, alpha: 0.55)
        }
        contentViewMargins = NSSize(width: 14, height: 12)
        translatesAutoresizingMaskIntoConstraints = false

        let titleText = NSTextField(labelWithString: title)
        titleText.font = NSFont.boldSystemFont(ofSize: 13)
        titleText.setContentHuggingPriority(.required, for: .horizontal)

        // Optional small grey text right of the title (where on the taskbar it is).
        let titleLabel: NSView
        if let subtitle = subtitle, !subtitle.isEmpty {
            let subtitleText = NSTextField(labelWithString: subtitle)
            subtitleText.font = NSFont.systemFont(ofSize: 11)
            subtitleText.textColor = .secondaryLabelColor
            subtitleText.lineBreakMode = .byTruncatingTail
            subtitleText.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            let header = NSStackView(views: [titleText, subtitleText])
            header.orientation = .horizontal
            header.alignment = .firstBaseline
            header.spacing = 8
            titleLabel = header
        } else {
            titleLabel = titleText
        }

        let stackView = NSStackView(views: [titleLabel] + rows)
        stackView.orientation = .vertical
        stackView.alignment = .leading
        stackView.distribution = .fill
        stackView.spacing = 10
        stackView.setCustomSpacing(12, after: titleLabel)
        if fillsWidth {
            stackView.alignment = .width
        }
        stackView.translatesAutoresizingMaskIntoConstraints = false

        // Separator lines between the parts of one widget: more air around them, and they
        // run across the whole box.
        for (index, row) in rows.enumerated() where row is SettingsSectionSeparator {
            if index > 0 {
                stackView.setCustomSpacing(14, after: rows[index - 1])
            }
            stackView.setCustomSpacing(14, after: row)
        }

        let content = NSView()
        content.addSubview(stackView)
        for row in rows where row is SettingsSectionSeparator {
            NSLayoutConstraint.activate([
                row.leadingAnchor.constraint(equalTo: content.leadingAnchor),
                row.trailingAnchor.constraint(equalTo: content.trailingAnchor)
            ])
        }
        NSLayoutConstraint.activate([
            stackView.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            fillsWidth
                ? stackView.trailingAnchor.constraint(equalTo: content.trailingAnchor)
                : stackView.trailingAnchor.constraint(lessThanOrEqualTo: content.trailingAnchor),
            stackView.topAnchor.constraint(equalTo: content.topAnchor),
            stackView.bottomAnchor.constraint(equalTo: content.bottomAnchor)
        ])
        contentView = content
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

/// Thin line between the parts of a grouped box (see `makeSectionedGroup`).
private final class SettingsSectionSeparator: NSBox {
    init() {
        super.init(frame: .zero)
        boxType = .separator
        translatesAutoresizingMaskIntoConstraints = false
        heightAnchor.constraint(equalToConstant: 1).isActive = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

private final class SettingsFlippedView: NSView {
    override var isFlipped: Bool {
        true
    }
}


/// WinDock: Settings > App Tray. Every running app (and every app you hid) with a tick box:
/// ticked = shown in the app tray, unticked = hidden from it.
private final class AppTrayAppListView: NSView, NSSearchFieldDelegate {
    private enum Filter: Int {
        case all
        case shown
        case hidden
    }

    private struct Entry {
        let bundleIdentifier: String
        let name: String
        let icon: NSImage?
        let isRunning: Bool
    }

    private static let listWidth: CGFloat = 470
    private static let rowHeight: CGFloat = 30

    private let settings: TaskbarSettings
    private let searchField = NSSearchField()
    private let filterControl = NSSegmentedControl(
        labels: ["All", "Shown", "Hidden"],
        trackingMode: .selectOne,
        target: nil,
        action: nil
    )
    private let countLabel = NSTextField(labelWithString: "")
    private let scrollView = NSScrollView()
    private let listStack = NSStackView()
    private let listDocument = SettingsFlippedView()
    private var namesByIdentifier: [String: String] = [:]
    private var checkboxesByIdentifier: [String: NSButton] = [:]
    private var cancellables = Set<AnyCancellable>()
    private var observers: [NSObjectProtocol] = []

    init(settings: TaskbarSettings) {
        self.settings = settings
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        searchField.placeholderString = "Search apps"
        searchField.delegate = self
        searchField.translatesAutoresizingMaskIntoConstraints = false

        filterControl.selectedSegment = 0
        filterControl.segmentStyle = .rounded
        filterControl.target = self
        filterControl.action = #selector(filterChanged(_:))
        filterControl.translatesAutoresizingMaskIntoConstraints = false

        countLabel.font = NSFont.systemFont(ofSize: 11)
        countLabel.textColor = .secondaryLabelColor
        countLabel.alignment = .right
        countLabel.translatesAutoresizingMaskIntoConstraints = false

        listStack.orientation = .vertical
        listStack.alignment = .leading
        listStack.spacing = 0
        listStack.edgeInsets = NSEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        listStack.translatesAutoresizingMaskIntoConstraints = false

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.hasVerticalScroller = true
        scrollView.borderType = .bezelBorder
        scrollView.drawsBackground = true
        scrollView.backgroundColor = .textBackgroundColor
        listDocument.translatesAutoresizingMaskIntoConstraints = false
        listDocument.addSubview(listStack)
        scrollView.documentView = listDocument

        addSubview(searchField)
        addSubview(filterControl)
        addSubview(countLabel)
        addSubview(scrollView)
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: Self.listWidth),

            searchField.topAnchor.constraint(equalTo: topAnchor),
            searchField.leadingAnchor.constraint(equalTo: leadingAnchor),
            searchField.widthAnchor.constraint(equalToConstant: 200),

            filterControl.centerYAnchor.constraint(equalTo: searchField.centerYAnchor),
            filterControl.leadingAnchor.constraint(equalTo: searchField.trailingAnchor, constant: 10),

            countLabel.centerYAnchor.constraint(equalTo: searchField.centerYAnchor),
            countLabel.leadingAnchor.constraint(greaterThanOrEqualTo: filterControl.trailingAnchor, constant: 10),
            countLabel.trailingAnchor.constraint(equalTo: trailingAnchor),

            scrollView.topAnchor.constraint(equalTo: searchField.bottomAnchor, constant: 10),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
            scrollView.heightAnchor.constraint(equalToConstant: 250),

            listDocument.topAnchor.constraint(equalTo: scrollView.contentView.topAnchor),
            listDocument.leadingAnchor.constraint(equalTo: scrollView.contentView.leadingAnchor),
            listDocument.trailingAnchor.constraint(equalTo: scrollView.contentView.trailingAnchor),
            listStack.topAnchor.constraint(equalTo: listDocument.topAnchor),
            listStack.leadingAnchor.constraint(equalTo: listDocument.leadingAnchor),
            listStack.trailingAnchor.constraint(equalTo: listDocument.trailingAnchor),
            listStack.bottomAnchor.constraint(equalTo: listDocument.bottomAnchor)
        ])

        settings.$hiddenTrayApps
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.reload() }
            .store(in: &cancellables)
        settings.$enableTrayIconHiding
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.reload() }
            .store(in: &cancellables)

        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.reload()
            })
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        let center = NSWorkspace.shared.notificationCenter
        observers.forEach(center.removeObserver)
    }

    func controlTextDidChange(_ obj: Notification) {
        reload()
    }

    @objc
    private func filterChanged(_ sender: NSSegmentedControl) {
        reload()
    }

    /// The tray only ever shows normal apps (the ones that can have windows), so the list
    /// holds those, plus every app you hid earlier, running or not.
    private func entries() -> [Entry] {
        var byIdentifier: [String: Entry] = [:]
        let ownIdentifier = Bundle.main.bundleIdentifier
        for application in NSWorkspace.shared.runningApplications where application.activationPolicy == .regular {
            guard let identifier = application.bundleIdentifier,
                  identifier != ownIdentifier,
                  byIdentifier[identifier] == nil else {
                continue
            }
            byIdentifier[identifier] = Entry(
                bundleIdentifier: identifier,
                name: application.localizedName ?? identifier,
                icon: application.icon,
                isRunning: true
            )
        }
        for (identifier, name) in settings.hiddenTrayApps where byIdentifier[identifier] == nil {
            var icon: NSImage?
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier) {
                icon = NSWorkspace.shared.icon(forFile: url.path)
            }
            byIdentifier[identifier] = Entry(bundleIdentifier: identifier, name: name, icon: icon, isRunning: false)
        }

        let query = searchField.stringValue.trimmingCharacters(in: .whitespaces)
        let filter = Filter(rawValue: filterControl.selectedSegment) ?? .all
        return byIdentifier.values
            .filter { entry in
                let isHidden = settings.hiddenTrayApps[entry.bundleIdentifier] != nil
                switch filter {
                case .all: break
                case .shown: if isHidden { return false }
                case .hidden: if !isHidden { return false }
                }
                return query.isEmpty
                    || entry.name.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func reload() {
        let offset = scrollView.contentView.bounds.origin
        listStack.arrangedSubviews.forEach { view in
            listStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        namesByIdentifier = [:]
        checkboxesByIdentifier = [:]

        let items = entries()
        for entry in items {
            namesByIdentifier[entry.bundleIdentifier] = entry.name
            listStack.addArrangedSubview(makeRow(for: entry))
        }

        if items.isEmpty {
            let label = NSTextField(labelWithString: "No apps found")
            label.textColor = .secondaryLabelColor
            listStack.addArrangedSubview(label)
        }

        let hiddenCount = settings.hiddenTrayApps.count
        countLabel.stringValue = hiddenCount == 0 ? "\(items.count) apps" : "\(items.count) apps, \(hiddenCount) hidden"

        scrollView.layoutSubtreeIfNeeded()
        scrollView.contentView.scroll(to: offset)
        scrollView.reflectScrolledClipView(scrollView.contentView)
    }

    private func makeRow(for entry: Entry) -> NSView {
        let checkbox = NSButton(checkboxWithTitle: "", target: self, action: #selector(toggled(_:)))
        checkbox.identifier = NSUserInterfaceItemIdentifier(entry.bundleIdentifier)
        checkbox.state = settings.hiddenTrayApps[entry.bundleIdentifier] == nil ? .on : .off
        checkbox.isEnabled = settings.enableTrayIconHiding
        checkboxesByIdentifier[entry.bundleIdentifier] = checkbox

        let iconView = NSImageView()
        iconView.image = entry.icon
        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.widthAnchor.constraint(equalToConstant: 22).isActive = true
        iconView.heightAnchor.constraint(equalToConstant: 22).isActive = true

        let nameLabel = NSTextField(labelWithString: entry.name)
        nameLabel.lineBreakMode = .byTruncatingTail
        nameLabel.isEnabled = settings.enableTrayIconHiding
        nameLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        var views: [NSView] = [checkbox, iconView, nameLabel]
        if !entry.isRunning {
            let note = NSTextField(labelWithString: "not running")
            note.font = NSFont.systemFont(ofSize: 11)
            note.textColor = .tertiaryLabelColor
            views.append(note)
        }

        let row = NSStackView(views: views)
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 8
        row.setCustomSpacing(4, after: checkbox)
        row.translatesAutoresizingMaskIntoConstraints = false
        row.heightAnchor.constraint(equalToConstant: Self.rowHeight).isActive = true

        // A click on the icon or the name toggles the box too.
        for clickable in [iconView, nameLabel] as [NSView] {
            let recognizer = NSClickGestureRecognizer(target: self, action: #selector(rowClicked(_:)))
            clickable.identifier = NSUserInterfaceItemIdentifier(entry.bundleIdentifier)
            clickable.addGestureRecognizer(recognizer)
        }
        return row
    }

    @objc
    private func rowClicked(_ sender: NSClickGestureRecognizer) {
        guard settings.enableTrayIconHiding,
              let identifier = sender.view?.identifier?.rawValue,
              let checkbox = checkboxesByIdentifier[identifier] else {
            return
        }
        checkbox.state = checkbox.state == .on ? .off : .on
        toggled(checkbox)
    }

    @objc
    private func toggled(_ sender: NSButton) {
        guard let identifier = sender.identifier?.rawValue else {
            return
        }
        if sender.state == .on {
            settings.showTrayApp(bundleIdentifier: identifier)
        } else {
            settings.hideTrayApp(bundleIdentifier: identifier, name: namesByIdentifier[identifier] ?? identifier)
        }
    }
}
