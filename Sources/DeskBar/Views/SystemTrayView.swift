import AppKit
import Carbon
import Combine
import CoreAudio
import IOBluetooth

/// WinDock: system tray between the app tray and the clock: volume, network, Bluetooth,
/// battery, keyboard input source and eject. Each item is turned on or off in
/// Settings > Widgets > System tray. Item widths are fixed, so the taskbar only re-plans
/// its layout when an item appears or disappears.
final class SystemTrayView: NSStackView, PorcelainTrayContent {
    var porcelainTrayViews: [NSView] { arrangedSubviews.filter { $0 is SystemTrayItemView } }

    var preferredWidthDidChange: (() -> Void)?

    static let itemWidth: CGFloat = 28
    static let textItemWidth: CGFloat = 30

    private let settings: TaskbarSettings
    private let volumeItem = SystemTrayItemView(width: SystemTrayView.itemWidth)
    private let networkItem = SystemTrayItemView(width: SystemTrayView.itemWidth)
    private let bluetoothItem = SystemTrayItemView(width: SystemTrayView.itemWidth)
    private let batteryItem = SystemTrayItemView(width: SystemTrayView.itemWidth)
    private let inputSourceItem = SystemTrayItemView(width: SystemTrayView.textItemWidth)
    private let ejectItem = SystemTrayItemView(width: SystemTrayView.itemWidth)
    private let leadingSeparator = TaskbarSeparatorView()
    private let trailingSeparator = TaskbarSeparatorView()
    private var cancellables = Set<AnyCancellable>()
    private var refreshTimer: Timer?
    private var lastReportedWidth: CGFloat = -1
    private var volumeSlider: NSSlider?
    private let soundPanel = SoundPanelController()

    init(settings: TaskbarSettings) {
        self.settings = settings
        super.init(frame: .zero)

        orientation = .horizontal
        alignment = .centerY
        distribution = .fill
        spacing = 0
        edgeInsets = NSEdgeInsets(top: 0, left: 0, bottom: 0, right: 0)
        translatesAutoresizingMaskIntoConstraints = false
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)

        // Same order as the Windows notification area: input, eject, network, sound, battery.
        // Separator slots on both sides: always there (padding), line drawn only when
        // "Show separator lines" is on.
        addArrangedSubview(leadingSeparator)
        for item in [inputSourceItem, ejectItem, bluetoothItem, networkItem, volumeItem, batteryItem] {
            addArrangedSubview(item)
        }
        addArrangedSubview(trailingSeparator)

        configureItems()
        bindSettings()
        observeSystem()
        refreshAll()

        refreshTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            self?.refreshAll()
        }
    }

    @available(*, unavailable)
    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        refreshTimer?.invalidate()
        DistributedNotificationCenter.default().removeObserver(self)
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    func preferredContentWidth() -> CGFloat {
        let items = arrangedSubviews.compactMap { $0 as? SystemTrayItemView }.filter { !$0.isHidden }
        guard !items.isEmpty else {
            return 0
        }
        var width = TaskbarSeparatorView.slotWidth * 2
        for item in items {
            width += item.itemWidth
        }
        return width
    }

    // MARK: Setup

    private func configureItems() {
        // Click: the sound panel. Right-click: the classic menu.
        volumeItem.menuProvider = { [weak self] in
            self?.soundPanel.close()
            return self?.makeVolumeMenu()
        }
        volumeItem.clickHandler = { [weak self] in
            guard let self = self else {
                return
            }
            self.soundPanel.toggle(above: self.volumeItem)
        }
        soundPanel.didChangeVolume = { [weak self] in self?.refreshVolume() }
        volumeItem.scrollHandler = { deltaY in
            let current = SystemAudio.volume() ?? 0
            let step: Float = deltaY > 0 ? 0.0625 : -0.0625
            SystemAudio.setVolume(current + step)
            if SystemAudio.isMuted() {
                SystemAudio.setMuted(false)
            }
        }
        volumeItem.alternateMenuProvider = { [weak self] in self?.makeOutputMenu() }
        volumeItem.middleClickHandler = {
            SystemAudio.setMuted(!SystemAudio.isMuted())
        }
        volumeItem.afterAction = { [weak self] in self?.refreshVolume() }

        networkItem.menuProvider = { [weak self] in self?.makeNetworkMenu() }
        networkItem.afterAction = { [weak self] in self?.refreshNetwork() }

        bluetoothItem.menuProvider = { [weak self] in self?.makeBluetoothMenu() }
        bluetoothItem.afterAction = { [weak self] in self?.refreshBluetooth() }

        batteryItem.menuProvider = { [weak self] in self?.makeBatteryMenu() }

        inputSourceItem.menuProvider = { [weak self] in self?.makeInputSourceMenu() }
        inputSourceItem.afterAction = { [weak self] in self?.refreshInputSource() }

        ejectItem.menuProvider = { [weak self] in self?.makeEjectMenu() }
        ejectItem.image = SystemTrayIcons.eject()
    }

    private func bindSettings() {
        let changes: [AnyPublisher<Void, Never>] = [
            settings.$showTrayVolume.map { _ in () }.eraseToAnyPublisher(),
            settings.$showTrayNetwork.map { _ in () }.eraseToAnyPublisher(),
            settings.$showTrayBluetooth.map { _ in () }.eraseToAnyPublisher(),
            settings.$showTrayBattery.map { _ in () }.eraseToAnyPublisher(),
            settings.$showTrayInputSource.map { _ in () }.eraseToAnyPublisher(),
            settings.$showTrayEject.map { _ in () }.eraseToAnyPublisher()
        ]
        Publishers.MergeMany(changes)
            .dropFirst(changes.count)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refreshAll()
            }
            .store(in: &cancellables)

        settings.$showZoneSeparators
            .receive(on: RunLoop.main)
            .sink { [weak self] isVisible in
                self?.leadingSeparator.isLineVisible = isVisible
                self?.trailingSeparator.isLineVisible = isVisible
            }
            .store(in: &cancellables)
    }

    private func observeSystem() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(networkDidChange(_:)),
            name: SystemNetwork.didChangeNotification,
            object: nil
        )

        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(inputSourceDidChange(_:)),
            name: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil
        )

        let workspaceCenter = NSWorkspace.shared.notificationCenter
        workspaceCenter.addObserver(self, selector: #selector(volumesDidChange(_:)), name: NSWorkspace.didMountNotification, object: nil)
        workspaceCenter.addObserver(self, selector: #selector(volumesDidChange(_:)), name: NSWorkspace.didUnmountNotification, object: nil)
    }

    @objc
    private func networkDidChange(_ notification: Notification) {
        refreshNetwork()
    }

    @objc
    private func inputSourceDidChange(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            self?.refreshInputSource()
        }
    }

    @objc
    private func volumesDidChange(_ notification: Notification) {
        refreshEject()
        reportWidthIfChanged()
    }

    // MARK: Refresh

    private func refreshAll() {
        refreshVolume()
        refreshNetwork()
        refreshBluetooth()
        refreshBattery()
        refreshInputSource()
        refreshEject()
        reportWidthIfChanged()
    }

    private func reportWidthIfChanged() {
        let width = preferredContentWidth()
        isHidden = width == 0
        guard abs(width - lastReportedWidth) >= 0.5 else {
            return
        }
        lastReportedWidth = width
        invalidateIntrinsicContentSize()
        superview?.needsLayout = true
        preferredWidthDidChange?()
    }

    private func refreshVolume() {
        volumeItem.isHidden = !settings.showTrayVolume
        guard settings.showTrayVolume else {
            soundPanel.close()
            return
        }
        let volume = SystemAudio.volume()
        let muted = SystemAudio.isMuted()
        volumeItem.image = SystemTrayIcons.speaker(level: muted ? nil : volume)
        let status: String
        if let volume = volume {
            status = muted ? "Sound: muted" : "Sound: \(Int((volume * 100).rounded())) %"
        } else {
            status = "Sound"
        }
        volumeItem.toolTip = status + "\nScroll: volume · Middle-click: mute · ⌥-click: output"
        if let slider = volumeSlider, let volume = volume {
            slider.doubleValue = Double(volume)
        }
    }

    private func refreshNetwork() {
        networkItem.isHidden = !settings.showTrayNetwork
        guard settings.showTrayNetwork else {
            return
        }
        let network = SystemNetwork.shared
        switch network.kind {
        case .wifi:
            networkItem.image = SystemTrayIcons.wifi(bars: network.wifiBars)
            networkItem.toolTip = "Wi-Fi: \(network.wifiName ?? "connected")"
        case .ethernet:
            networkItem.image = SystemTrayIcons.ethernet()
            networkItem.toolTip = "Ethernet: connected"
        case .other:
            networkItem.image = SystemTrayIcons.ethernet()
            networkItem.toolTip = "Network: connected"
        case .offline:
            networkItem.image = SystemTrayIcons.wifi(bars: 0)
            networkItem.toolTip = network.isWiFiPoweredOn ? "Not connected" : "Wi-Fi is off"
        }
        networkItem.isDimmed = network.kind == .offline
    }

    private func refreshBluetooth() {
        let available = SystemBluetooth.isAvailable
        bluetoothItem.isHidden = !settings.showTrayBluetooth || !available
        guard settings.showTrayBluetooth, available else {
            return
        }
        let poweredOn = SystemBluetooth.isPoweredOn
        bluetoothItem.image = SystemTrayIcons.bluetooth()
        bluetoothItem.isDimmed = !poweredOn
        bluetoothItem.toolTip = poweredOn ? "Bluetooth: on" : "Bluetooth: off"
    }

    private func refreshBattery() {
        let status = settings.showTrayBattery ? SystemBattery.status() : nil
        batteryItem.isHidden = status == nil
        guard let battery = status else {
            return
        }
        batteryItem.image = SystemTrayIcons.battery(percent: battery.percent, charging: battery.isCharging || battery.isOnACPower)
        let state = battery.isCharging ? ", charging" : (battery.isOnACPower ? ", plugged in" : "")
        batteryItem.toolTip = "Battery: \(battery.percent) %\(state)"
    }

    private func refreshInputSource() {
        inputSourceItem.isHidden = !settings.showTrayInputSource
        guard settings.showTrayInputSource else {
            return
        }
        let current = SystemInputSources.current()
        inputSourceItem.text = current?.shortName ?? "?"
        inputSourceItem.toolTip = current?.name ?? "Keyboard"
    }

    private func refreshEject() {
        let volumes = settings.showTrayEject ? SystemVolumes.removable() : []
        ejectItem.isHidden = volumes.isEmpty
        ejectItem.toolTip = volumes.count == 1 ? "Eject \(volumes[0].name)" : "Eject"
    }

    // MARK: Menus

    private func makeVolumeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(Self.header("Sound"))

        let slider = NSSlider(value: Double(SystemAudio.volume() ?? 0), minValue: 0, maxValue: 1, target: self, action: #selector(volumeSliderChanged(_:)))
        slider.isContinuous = true
        slider.frame = NSRect(x: 18, y: 6, width: 184, height: 20)
        let container = NSView(frame: NSRect(x: 0, y: 0, width: 220, height: 32))
        container.addSubview(slider)
        let sliderItem = NSMenuItem()
        sliderItem.view = container
        menu.addItem(sliderItem)
        volumeSlider = slider

        let muteItem = NSMenuItem(title: "Mute", action: #selector(toggleMute(_:)), keyEquivalent: "")
        muteItem.target = self
        muteItem.state = SystemAudio.isMuted() ? .on : .off
        menu.addItem(muteItem)

        let devices = SystemAudio.outputDevices()
        if devices.count > 1 {
            menu.addItem(.separator())
            menu.addItem(Self.header("Output"))
            let currentDevice = SystemAudio.defaultOutputDevice()
            for device in devices {
                let item = NSMenuItem(title: device.name, action: #selector(chooseOutputDevice(_:)), keyEquivalent: "")
                item.target = self
                item.tag = Int(device.id)
                item.state = device.id == currentDevice ? .on : .off
                item.indentationLevel = 1
                menu.addItem(item)
            }
        }

        menu.addItem(.separator())
        menu.addItem(actionItem("Sound Preferences…", #selector(openSoundPreferences(_:))))
        return menu
    }

    /// ⌥-click on the volume icon: just the output devices (speakers, headphones, AirPlay…).
    private func makeOutputMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(Self.header("Output"))
        let currentDevice = SystemAudio.defaultOutputDevice()
        let devices = SystemAudio.outputDevices()
        if devices.isEmpty {
            let none = NSMenuItem(title: "No output devices", action: nil, keyEquivalent: "")
            none.isEnabled = false
            menu.addItem(none)
        }
        for device in devices {
            let item = NSMenuItem(title: device.name, action: #selector(chooseOutputDevice(_:)), keyEquivalent: "")
            item.target = self
            item.tag = Int(device.id)
            item.state = device.id == currentDevice ? .on : .off
            menu.addItem(item)
        }
        menu.addItem(.separator())
        menu.addItem(actionItem("Sound Preferences…", #selector(openSoundPreferences(_:))))
        return menu
    }

    private func makeNetworkMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        let network = SystemNetwork.shared

        switch network.kind {
        case .wifi:
            menu.addItem(Self.header("Wi-Fi: \(network.wifiName ?? "connected")"))
        case .ethernet:
            menu.addItem(Self.header("Ethernet: connected"))
        case .other:
            menu.addItem(Self.header("Network: connected"))
        case .offline:
            menu.addItem(Self.header("Not connected"))
        }

        if network.wifiInterface != nil {
            let poweredOn = network.isWiFiPoweredOn
            menu.addItem(actionItem(poweredOn ? "Turn Wi-Fi Off" : "Turn Wi-Fi On", #selector(toggleWiFi(_:))))
        }

        menu.addItem(.separator())
        menu.addItem(actionItem("Network Preferences…", #selector(openNetworkPreferences(_:))))
        return menu
    }

    private func makeBluetoothMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        let poweredOn = SystemBluetooth.isPoweredOn
        menu.addItem(Self.header(poweredOn ? "Bluetooth: On" : "Bluetooth: Off"))

        if SystemBluetooth.canTogglePower {
            menu.addItem(actionItem(poweredOn ? "Turn Bluetooth Off" : "Turn Bluetooth On", #selector(toggleBluetooth(_:))))
        }

        if poweredOn {
            let devices = SystemBluetooth.pairedDevices()
            if !devices.isEmpty {
                menu.addItem(.separator())
                menu.addItem(Self.header("Devices"))
                for device in devices {
                    let item = NSMenuItem(title: device.nameOrAddress ?? "Device", action: #selector(toggleBluetoothDevice(_:)), keyEquivalent: "")
                    item.target = self
                    item.representedObject = device
                    item.state = device.isConnected() ? .on : .off
                    item.indentationLevel = 1
                    item.toolTip = device.isConnected() ? "Click to disconnect" : "Click to connect"
                    menu.addItem(item)
                }
            }
        }

        menu.addItem(.separator())
        menu.addItem(actionItem("Bluetooth Preferences…", #selector(openBluetoothPreferences(_:))))
        return menu
    }

    private func makeBatteryMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        if let battery = SystemBattery.status() {
            menu.addItem(Self.header("Battery: \(battery.percent) %"))
            let source = battery.isOnACPower ? "Power source: power adapter" : "Power source: battery"
            menu.addItem(Self.header(source))
        }
        menu.addItem(.separator())
        menu.addItem(actionItem("Energy Saver Preferences…", #selector(openEnergyPreferences(_:))))
        return menu
    }

    private func makeInputSourceMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(Self.header("Keyboard"))
        let currentID = SystemInputSources.current()?.id
        for source in SystemInputSources.selectable() {
            let item = NSMenuItem(title: "\(source.shortName)   \(source.name)", action: #selector(chooseInputSource(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = source.id
            item.state = source.id == currentID ? .on : .off
            item.indentationLevel = 1
            menu.addItem(item)
        }
        menu.addItem(.separator())
        menu.addItem(actionItem("Keyboard Preferences…", #selector(openKeyboardPreferences(_:))))
        return menu
    }

    private func makeEjectMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(Self.header("Eject"))
        for volume in SystemVolumes.removable() {
            let item = NSMenuItem(title: volume.name, action: #selector(ejectVolume(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = volume.url
            item.image = NSWorkspace.shared.icon(forFile: volume.url.path)
            item.image?.size = NSSize(width: 16, height: 16)
            item.indentationLevel = 1
            menu.addItem(item)
        }
        return menu
    }

    private static func header(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    private func actionItem(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    // MARK: Actions

    @objc
    private func volumeSliderChanged(_ sender: NSSlider) {
        SystemAudio.setVolume(Float(sender.doubleValue))
        if SystemAudio.isMuted() {
            SystemAudio.setMuted(false)
        }
        refreshVolume()
    }

    @objc
    private func toggleMute(_ sender: NSMenuItem) {
        SystemAudio.setMuted(!SystemAudio.isMuted())
        refreshVolume()
    }

    @objc
    private func chooseOutputDevice(_ sender: NSMenuItem) {
        SystemAudio.setDefaultOutputDevice(AudioDeviceID(sender.tag))
        refreshVolume()
    }

    @objc
    private func toggleWiFi(_ sender: NSMenuItem) {
        SystemNetwork.shared.setWiFiPower(!SystemNetwork.shared.isWiFiPoweredOn)
        refreshNetwork()
    }

    @objc
    private func toggleBluetooth(_ sender: NSMenuItem) {
        SystemBluetooth.setPower(!SystemBluetooth.isPoweredOn)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.refreshBluetooth()
        }
    }

    @objc
    private func toggleBluetoothDevice(_ sender: NSMenuItem) {
        guard let device = sender.representedObject as? IOBluetoothDevice else {
            return
        }
        SystemBluetooth.toggleConnection(device)
    }

    @objc
    private func chooseInputSource(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String,
              let source = SystemInputSources.selectable().first(where: { $0.id == id }) else {
            return
        }
        SystemInputSources.select(source)
        refreshInputSource()
    }

    @objc
    private func ejectVolume(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL,
              let volume = SystemVolumes.removable().first(where: { $0.url == url }) else {
            return
        }
        SystemVolumes.eject(volume) { [weak self] succeeded in
            if !succeeded {
                let alert = NSAlert()
                alert.messageText = "\"\(volume.name)\" could not be ejected"
                alert.informativeText = "It may be in use by an app. Quit the app and try again."
                alert.runModal()
            }
            self?.refreshEject()
            self?.reportWidthIfChanged()
        }
    }

    @objc private func openSoundPreferences(_ sender: Any?) { SystemPreferencePane.open("Sound") }
    @objc private func openNetworkPreferences(_ sender: Any?) { SystemPreferencePane.open("Network") }
    @objc private func openBluetoothPreferences(_ sender: Any?) { SystemPreferencePane.open("Bluetooth") }
    @objc private func openEnergyPreferences(_ sender: Any?) { SystemPreferencePane.open("EnergySaver") }
    @objc private func openKeyboardPreferences(_ sender: Any?) { SystemPreferencePane.open("Keyboard") }
}

// MARK: - Item view

/// One icon (or short text) in the system tray, with hover highlight. A click shows the
/// item's menu above it; the scroll wheel goes to `scrollHandler` (volume, one step per call).
final class SystemTrayItemView: NSView {
    let itemWidth: CGFloat
    var menuProvider: (() -> NSMenu?)?
    var scrollHandler: ((CGFloat) -> Void)?
    /// Shown instead of `menuProvider`'s menu when the item is Option-clicked.
    var alternateMenuProvider: (() -> NSMenu?)?
    /// Replaces the menu on a plain click (volume: the sound panel).
    var clickHandler: (() -> Void)?
    /// Runs on a middle click (volume: mute on/off).
    var middleClickHandler: (() -> Void)?
    var afterAction: (() -> Void)?

    var image: NSImage? {
        didSet {
            imageView.image = image
            imageView.isHidden = image == nil || text != nil
        }
    }

    var text: String? {
        didSet {
            label.stringValue = text ?? ""
            label.isHidden = text == nil
            imageView.isHidden = image == nil || text != nil
        }
    }

    var isDimmed = false {
        didSet {
            imageView.alphaValue = isDimmed ? 0.4 : 1
            label.alphaValue = isDimmed ? 0.4 : 1
        }
    }

    private let imageView = NSImageView()
    private let label = NSTextField(labelWithString: "")
    private var trackingAreaRef: NSTrackingArea?
    private var isHovered = false {
        didSet {
            updateBackground()
        }
    }

    init(width: CGFloat) {
        itemWidth = width
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: 32))
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 6

        // Posted when the theme changes too.
        NotificationCenter.default.addObserver(self, selector: #selector(appearanceDidChange(_:)), name: WidgetTint.didChange, object: nil)

        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.contentTintColor = .labelColor
        addSubview(imageView)

        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = NSFont.systemFont(ofSize: 11, weight: .semibold)
        label.alignment = .center
        label.textColor = .labelColor
        label.isHidden = true
        addSubview(label)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: width),
            heightAnchor.constraint(equalToConstant: 32),
            imageView.centerXAnchor.constraint(equalTo: centerXAnchor),
            imageView.centerYAnchor.constraint(equalTo: centerYAnchor),
            imageView.widthAnchor.constraint(equalToConstant: 18),
            imageView.heightAnchor.constraint(equalToConstant: 18),
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: itemWidth, height: 32)
    }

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
        if event.modifierFlags.contains(.option), let alternate = alternateMenuProvider?() {
            show(alternate)
            return
        }
        if let clickHandler = clickHandler {
            clickHandler()
            return
        }
        showMenu()
    }

    override func rightMouseDown(with event: NSEvent) {
        showMenu()
    }

    override func otherMouseDown(with event: NSEvent) {
        guard event.buttonNumber == 2, let middleClickHandler = middleClickHandler else {
            super.otherMouseDown(with: event)
            return
        }
        middleClickHandler()
        afterAction?()
    }

    /// Trackpad / Magic Mouse scrolling sends many small deltas; collect them so one
    /// volume step needs a deliberate swipe instead of jumping to 0 or 100 %.
    private var scrollAccumulator: CGFloat = 0

    override func scrollWheel(with event: NSEvent) {
        guard let scrollHandler = scrollHandler else {
            super.scrollWheel(with: event)
            return
        }
        // Ignore the inertia that keeps coming after the fingers leave the trackpad.
        if !event.momentumPhase.isEmpty {
            return
        }
        var delta = event.scrollingDeltaY
        if event.isDirectionInvertedFromDevice {
            delta = -delta
        }
        if event.hasPreciseScrollingDeltas {
            if event.phase.contains(.began) {
                scrollAccumulator = 0
            }
            scrollAccumulator += delta
            let threshold: CGFloat = 12
            var stepped = false
            while abs(scrollAccumulator) >= threshold {
                let direction: CGFloat = scrollAccumulator > 0 ? 1 : -1
                scrollHandler(direction)
                scrollAccumulator -= direction * threshold
                stepped = true
            }
            if stepped {
                afterAction?()
            }
            return
        }
        // Ordinary mouse wheel: one notch = one step.
        guard abs(delta) > 0.1 else {
            return
        }
        scrollHandler(delta)
        afterAction?()
    }

    private func showMenu() {
        guard let menu = menuProvider?() else {
            return
        }
        show(menu)
    }

    private func show(_ menu: NSMenu) {
        isHovered = false
        _ = menu.popUp(positioning: nil, at: NSPoint(x: 0, y: bounds.height + 4), in: self)
        afterAction?()
    }

    @objc
    private func appearanceDidChange(_ notification: Notification) {
        updateBackground()
    }

    private func updateBackground() {
        // Porcelain: the highlight is a key inside the tray, drawn below.
        let porcelain = Porcelain.isCurrent
        layer?.backgroundColor = resolvedCGColor(isHovered && !porcelain ? TaskbarTheme.subtleFill(0.1) : NSColor.clear)
        imageView.contentTintColor = porcelain ? Porcelain.ink : .labelColor
        label.textColor = porcelain ? Porcelain.ink : .labelColor
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard isHovered, Porcelain.isCurrent else {
            return
        }
        let key = NSRect(x: 0, y: bounds.midY - 14, width: bounds.width, height: 28)
        Porcelain.drawKey(key, fill: Porcelain.rgb(0xF4F2ED), isPressed: false, flipped: isFlipped)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateBackground()
    }
}

// MARK: - Icons

/// Drawn template icons (SF Symbols are not available on macOS 10.15).
enum SystemTrayIcons {
    private static let size = NSSize(width: 18, height: 18)

    private static func template(_ draw: @escaping (NSRect) -> Void) -> NSImage {
        let image = NSImage(size: size, flipped: false) { rect in
            NSColor.black.setFill()
            NSColor.black.setStroke()
            draw(rect)
            return true
        }
        image.isTemplate = true
        return image
    }

    /// Speaker with 0-3 sound waves; nil level draws a muted speaker (with an x).
    static func speaker(level: Float?) -> NSImage {
        let waves: Int
        if let level = level {
            if level <= 0.01 {
                waves = 0
            } else if level < 0.34 {
                waves = 1
            } else if level < 0.67 {
                waves = 2
            } else {
                waves = 3
            }
        } else {
            waves = -1
        }

        return template { rect in
            let body = NSBezierPath()
            body.move(to: NSPoint(x: rect.minX + 1.5, y: rect.midY - 2.5))
            body.line(to: NSPoint(x: rect.minX + 4.5, y: rect.midY - 2.5))
            body.line(to: NSPoint(x: rect.minX + 8.5, y: rect.midY - 6.5))
            body.line(to: NSPoint(x: rect.minX + 8.5, y: rect.midY + 6.5))
            body.line(to: NSPoint(x: rect.minX + 4.5, y: rect.midY + 2.5))
            body.line(to: NSPoint(x: rect.minX + 1.5, y: rect.midY + 2.5))
            body.close()
            body.fill()

            let center = NSPoint(x: rect.minX + 8, y: rect.midY)
            if waves < 0 {
                let cross = NSBezierPath()
                cross.lineWidth = 1.6
                cross.lineCapStyle = .round
                cross.move(to: NSPoint(x: rect.minX + 11, y: rect.midY - 3))
                cross.line(to: NSPoint(x: rect.minX + 17, y: rect.midY + 3))
                cross.move(to: NSPoint(x: rect.minX + 11, y: rect.midY + 3))
                cross.line(to: NSPoint(x: rect.minX + 17, y: rect.midY - 3))
                cross.stroke()
                return
            }
            if waves == 0 {
                return
            }
            for index in 1...waves {
                let radius = CGFloat(index) * 3 + 0.5
                let wave = NSBezierPath()
                wave.lineWidth = 1.5
                wave.lineCapStyle = .round
                wave.appendArc(withCenter: center, radius: radius, startAngle: -45, endAngle: 45)
                wave.stroke()
            }
        }
    }

    /// Wi-Fi fan with 0-3 active bars; inactive bars are faint.
    static func wifi(bars: Int) -> NSImage {
        template { rect in
            let center = NSPoint(x: rect.midX, y: rect.minY + 3)
            let dot = NSBezierPath(ovalIn: NSRect(x: center.x - 1.6, y: center.y - 1.6, width: 3.2, height: 3.2))
            NSColor.black.withAlphaComponent(bars > 0 ? 1 : 0.35).setFill()
            dot.fill()

            for index in 1...3 {
                let radius = CGFloat(index) * 4 + 1
                let arc = NSBezierPath()
                arc.lineWidth = 1.7
                arc.lineCapStyle = .round
                arc.appendArc(withCenter: center, radius: radius, startAngle: 45, endAngle: 135)
                NSColor.black.withAlphaComponent(index <= bars ? 1 : 0.3).setStroke()
                arc.stroke()
            }
        }
    }

    /// Two screens joined by a cable (wired network).
    static func ethernet() -> NSImage {
        template { rect in
            let outline = NSBezierPath(roundedRect: NSRect(x: rect.minX + 3, y: rect.minY + 7, width: 12, height: 9), xRadius: 1.5, yRadius: 1.5)
            outline.lineWidth = 1.5
            outline.stroke()
            NSBezierPath.fill(NSRect(x: rect.midX - 0.75, y: rect.minY + 3, width: 1.5, height: 4))
            NSBezierPath.fill(NSRect(x: rect.minX + 4, y: rect.minY + 2, width: 10, height: 1.5))
        }
    }

    /// Bluetooth rune.
    static func bluetooth() -> NSImage {
        template { rect in
            let midX = rect.midX - 0.5
            let top = rect.maxY - 2
            let bottom = rect.minY + 2
            let rune = NSBezierPath()
            rune.lineWidth = 1.6
            rune.lineCapStyle = .round
            rune.lineJoinStyle = .round
            rune.move(to: NSPoint(x: midX - 4, y: rect.minY + 5.5))
            rune.line(to: NSPoint(x: midX + 4, y: rect.maxY - 6))
            rune.line(to: NSPoint(x: midX, y: top))
            rune.line(to: NSPoint(x: midX, y: bottom))
            rune.line(to: NSPoint(x: midX + 4, y: rect.minY + 6))
            rune.line(to: NSPoint(x: midX - 4, y: rect.maxY - 5.5))
            rune.stroke()
        }
    }

    /// Battery outline filled to `percent`, with a lightning bolt when charging.
    static func battery(percent: Int, charging: Bool) -> NSImage {
        template { rect in
            let body = NSRect(x: rect.minX + 1, y: rect.midY - 4.5, width: 14, height: 9)
            let outline = NSBezierPath(roundedRect: body, xRadius: 2, yRadius: 2)
            outline.lineWidth = 1.3
            outline.stroke()
            NSBezierPath.fill(NSRect(x: body.maxX + 0.8, y: rect.midY - 1.75, width: 1.5, height: 3.5))

            let fraction = CGFloat(min(100, max(0, percent))) / 100
            let inner = body.insetBy(dx: 2, dy: 2)
            NSBezierPath(rect: NSRect(x: inner.minX, y: inner.minY, width: max(1, inner.width * fraction), height: inner.height)).fill()

            if charging {
                let bolt = NSBezierPath()
                bolt.move(to: NSPoint(x: body.midX + 1, y: body.maxY + 1.5))
                bolt.line(to: NSPoint(x: body.midX - 2.5, y: body.midY - 0.5))
                bolt.line(to: NSPoint(x: body.midX, y: body.midY - 0.5))
                bolt.line(to: NSPoint(x: body.midX - 1, y: body.minY - 1.5))
                bolt.line(to: NSPoint(x: body.midX + 2.5, y: body.midY + 0.5))
                bolt.line(to: NSPoint(x: body.midX, y: body.midY + 0.5))
                bolt.close()
                NSGraphicsContext.current?.compositingOperation = .clear
                bolt.lineWidth = 2
                bolt.stroke()
                NSGraphicsContext.current?.compositingOperation = .sourceOver
                bolt.fill()
            }
        }
    }

    /// Eject symbol: triangle above a bar.
    static func eject() -> NSImage {
        template { rect in
            let triangle = NSBezierPath()
            triangle.move(to: NSPoint(x: rect.midX, y: rect.maxY - 3))
            triangle.line(to: NSPoint(x: rect.minX + 3, y: rect.midY - 1))
            triangle.line(to: NSPoint(x: rect.maxX - 3, y: rect.midY - 1))
            triangle.close()
            triangle.fill()
            NSBezierPath.fill(NSRect(x: rect.minX + 3, y: rect.minY + 3, width: rect.width - 6, height: 2.2))
        }
    }
}
