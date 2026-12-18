import AppKit
import Combine

/// WinDock: the Start button. Icon and action come from Settings > Start button.
final class AppsLauncherButtonView: NSView {
    private let settings: TaskbarSettings
    private var cancellables = Set<AnyCancellable>()
    private let iconView = NSImageView()
    private var trackingAreaRef: NSTrackingArea?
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

        configureSubviews()
        updateBackgroundColor()
        updateIconAndToolTip()

        Publishers.Merge3(
            settings.$startButtonIcon.map { _ in () },
            settings.$startButtonCustomIconPath.map { _ in () },
            settings.$startButtonAction.map { _ in () }
        )
        .receive(on: RunLoop.main)
        .sink { [weak self] _ in
            self?.updateIconAndToolTip()
        }
        .store(in: &cancellables)
    }

    private func updateIconAndToolTip() {
        iconView.image = StartButton.icon(for: settings)
        toolTip = StartButton.title(for: settings.startButtonAction)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: 36, height: 32)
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

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        guard !event.modifierFlags.contains(.control) else {
            showContextMenu(with: event)
            return
        }

        performClickAction(settings.clickAction(.startButton, .left), button: .left, event: event)
    }

    override func rightMouseDown(with event: NSEvent) {
        performClickAction(settings.clickAction(.startButton, .right), button: .right, event: event)
    }

    override func otherMouseDown(with event: NSEvent) {
        guard event.buttonNumber == 2 else {
            super.otherMouseDown(with: event)
            return
        }
        performClickAction(settings.clickAction(.startButton, .middle), button: .middle, event: event)
    }

    /// WinDock: Settings > Shortcuts for the Start button.
    private func performClickAction(_ action: TaskbarClickAction, button: ClickButton, event: NSEvent) {
        switch action {
        case .defaultBehavior:
            switch button {
            case .left, .doubleClick:
                IconClickFeedback.show(on: iconView)
                StartButton.perform(settings.startButtonAction, from: self)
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

    private func configureSubviews() {
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.wantsLayer = true
        iconView.imageScaling = .scaleProportionallyUpOrDown

        addSubview(iconView)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 36),
            heightAnchor.constraint(equalToConstant: 32),

            iconView.centerXAnchor.constraint(equalTo: centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 28),
            iconView.heightAnchor.constraint(equalToConstant: 28)
        ])
    }

    private func showContextMenu(with event: NSEvent) {
        let menu = NSMenu()
        menu.autoenablesItems = false

        let header = NSMenuItem(title: "Start button opens", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        for action in StartButtonAction.allCases {
            let item = NSMenuItem(
                title: StartButton.title(for: action),
                action: #selector(chooseAction(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = action.rawValue
            item.state = action == settings.startButtonAction ? .on : .off
            item.indentationLevel = 1
            menu.addItem(item)
        }

        menu.addItem(.separator())
        let hideItem = NSMenuItem(title: "Hide Start Button", action: #selector(hideStartButton(_:)), keyEquivalent: "")
        hideItem.target = self
        menu.addItem(hideItem)

        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    @objc
    private func chooseAction(_ sender: NSMenuItem) {
        guard let rawValue = sender.representedObject as? String,
              let action = StartButtonAction(rawValue: rawValue) else {
            return
        }
        settings.startButtonAction = action
    }

    @objc
    private func hideStartButton(_ sender: Any?) {
        settings.showStartButton = false
    }

    private func updateBackgroundColor() {
        layer?.backgroundColor = resolvedCGColor(
            isHovered ? TaskbarTheme.subtleFill(0.1) : NSColor.clear
        )
    }
}
