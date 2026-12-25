import AppKit
import Combine

/// WinDock: the Quick Commands widget. Collapsed it is one lightning-bolt button; expanded
/// it is one button per command you made, a "+" to add another, and the arrow to fold it in.
/// Right-click a command button to run, edit, move or remove it.

final class QuickCommandButton: CaptureToolButton {
    let command: QuickCommand

    init(command: QuickCommand) {
        self.command = command
        super.init(image: QuickCommandIcons.image(id: command.icon, size: 16), tooltip: command.name)
    }
}

final class QuickCommandsWidgetView: NSView, WidgetTinted, PorcelainTrayContent {
    let tintedWidget = TintedWidgetKind.quickCommands
    var porcelainTrayViews: [NSView] { stackView.arrangedSubviews.filter { !($0 is TaskbarSeparatorView) } }
    private static let separatorWidth: CGFloat = TaskbarSeparatorView.slotWidth
    private static let stackSpacing: CGFloat = 4
    private static let leadingInset: CGFloat = 4
    private static let widgetHeight: CGFloat = 32

    private let taskbarSettings: TaskbarSettings
    private let settings = QuickCommandSettings.shared
    private let stackView = NSStackView()
    private let separatorView = TaskbarSeparatorView()
    private let expandButton = CaptureToolButton(image: QuickCommandIcons.image(id: "bolt", size: 16), tooltip: "Quick commands")
    private let addButton = CaptureToolButton(image: QuickCommandIcons.image(id: "plus", size: 16), tooltip: "Add a command")
    private let collapseButton = CaptureToolButton(kind: .camera, tooltip: "Fold in")
    private var commandButtons: [QuickCommandButton] = []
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
        rebuildButtons()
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
        let point = convert(event.locationInWindow, from: nil)
        var hit: NSView? = stackView.hitTest(point)
        var target: QuickCommandButton?
        while let view = hit {
            if let button = view as? QuickCommandButton {
                target = button
                break
            }
            hit = view.superview
        }
        NSMenu.popUpContextMenu(makeContextMenu(for: target?.command), with: event, for: self)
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

        collapseButton.makeFoldHandle()
        stackView.addArrangedSubview(separatorView)
        stackView.addArrangedSubview(expandButton)
        stackView.addArrangedSubview(addButton)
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

        expandButton.target = self
        expandButton.action = #selector(expandWidget(_:))
        addButton.target = self
        addButton.action = #selector(addCommand(_:))
        collapseButton.target = self
        collapseButton.action = #selector(collapseWidget(_:))
    }

    private func bindState() {
        settings.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    self?.rebuildButtons()
                    self?.refresh()
                }
            }
            .store(in: &cancellables)

        taskbarSettings.$showZoneSeparators
            .receive(on: RunLoop.main)
            .sink { [weak self] isVisible in
                self?.separatorView.isLineVisible = isVisible
            }
            .store(in: &cancellables)
    }

    private func rebuildButtons() {
        for button in commandButtons {
            stackView.removeArrangedSubview(button)
            button.removeFromSuperview()
        }
        commandButtons = []
        let visible = Array(settings.commands.prefix(QuickCommandSettings.visibleLimit))
        // Command buttons sit between the expand button and the "+" button.
        var insertIndex = 2
        for command in visible {
            let button = QuickCommandButton(command: command)
            button.target = self
            button.action = #selector(runCommand(_:))
            button.setLabel(settings.showNames ? command.name : nil)
            stackView.insertArrangedSubview(button, at: insertIndex)
            insertIndex += 1
            commandButtons.append(button)
        }
    }

    // MARK: Layout

    private func refresh() {
        let collapsedLook = settings.collapsed
        separatorView.isLineVisible = taskbarSettings.showZoneSeparators
        expandButton.isHidden = !collapsedLook
        addButton.isHidden = collapsedLook
        collapseButton.isHidden = collapsedLook
        for button in commandButtons {
            button.isHidden = collapsedLook
        }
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
        if settings.collapsed {
            widths.append(28)
        } else {
            for button in commandButtons {
                widths.append(button.widthConstraint?.constant ?? 28)
            }
            widths.append(28)
            widths.append(CaptureToolButton.foldWidth)
        }
        let spacing = CGFloat(max(widths.count - 1, 0)) * Self.stackSpacing
        return Self.leadingInset + widths.reduce(0, +) + spacing
    }


    // MARK: Group separator

    /// True while the row is unfolded (it then gets its own separator line on the left).
    var isExpandedLook: Bool {
        !settings.collapsed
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
    private func runCommand(_ sender: Any?) {
        guard let button = sender as? QuickCommandButton else {
            return
        }
        QuickCommandRunner.shared.run(button.command, anchor: self)
        foldInAfterUse()
    }

    private func foldInAfterUse() {
        if settings.collapseAfterUse && !settings.collapsed {
            settings.collapsed = true
        }
    }

    @objc
    private func addCommand(_ sender: Any?) {
        edit(nil)
    }

    private func edit(_ command: QuickCommand?) {
        let editor = QuickCommandEditor(command: command)
        if let saved = editor.runModal() {
            settings.upsert(saved)
        }
    }

    @objc
    private func menuRun(_ sender: NSMenuItem) {
        if let command = sender.representedObject as? QuickCommandBox {
            QuickCommandRunner.shared.run(command.value, anchor: self)
            foldInAfterUse()
        }
    }

    @objc
    private func menuEdit(_ sender: NSMenuItem) {
        if let command = sender.representedObject as? QuickCommandBox {
            edit(command.value)
        }
    }

    @objc
    private func menuMoveLeft(_ sender: NSMenuItem) {
        if let command = sender.representedObject as? QuickCommandBox {
            settings.move(command.value, by: -1)
        }
    }

    @objc
    private func menuMoveRight(_ sender: NSMenuItem) {
        if let command = sender.representedObject as? QuickCommandBox {
            settings.move(command.value, by: 1)
        }
    }

    @objc
    private func menuRemove(_ sender: NSMenuItem) {
        guard let box = sender.representedObject as? QuickCommandBox else {
            return
        }
        let alert = NSAlert()
        alert.messageText = "Remove \"\(box.value.name)\"?"
        alert.informativeText = "The command is deleted from your quick commands."
        alert.addButton(withTitle: "Remove")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            settings.remove(box.value)
        }
    }

    @objc
    private func openCommandSettings(_ sender: Any?) {
        openSettingsHandler?()
    }

    @objc
    private func hideWidget(_ sender: Any?) {
        settings.showWidget = false
    }

    // MARK: Menu

    private func makeContextMenu(for command: QuickCommand?) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        func add(_ title: String, _ action: Selector, command: QuickCommand? = nil) {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self
            if let command = command {
                item.representedObject = QuickCommandBox(command)
            }
            menu.addItem(item)
        }

        if let command = command {
            add("Run \"\(command.name)\"", #selector(menuRun(_:)), command: command)
            add("Edit \"\(command.name)\"…", #selector(menuEdit(_:)), command: command)
            add("Move Left", #selector(menuMoveLeft(_:)), command: command)
            add("Move Right", #selector(menuMoveRight(_:)), command: command)
            add("Remove \"\(command.name)\"…", #selector(menuRemove(_:)), command: command)
            menu.addItem(.separator())
        }
        if settings.commands.count > QuickCommandSettings.visibleLimit {
            let overflow = NSMenu()
            for extra in settings.commands.dropFirst(QuickCommandSettings.visibleLimit) {
                let item = NSMenuItem(title: extra.name, action: #selector(menuRun(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = QuickCommandBox(extra)
                overflow.addItem(item)
            }
            let parent = NSMenuItem(title: "More Commands", action: nil, keyEquivalent: "")
            parent.submenu = overflow
            menu.addItem(parent)
            menu.addItem(.separator())
        }
        add("New Command…", #selector(addCommand(_:)))
        add(settings.collapsed ? "Expand Widget" : "Collapse Widget", settings.collapsed ? #selector(expandWidget(_:)) : #selector(collapseWidget(_:)))
        add("Quick Command Settings…", #selector(openCommandSettings(_:)))
        add("Hide Quick Commands Widget", #selector(hideWidget(_:)))
        return menu
    }
}

/// NSMenuItem.representedObject needs a class.
final class QuickCommandBox: NSObject {
    let value: QuickCommand

    init(_ value: QuickCommand) {
        self.value = value
    }
}
