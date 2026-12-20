import AppKit
import Combine

/// WinDock: Settings > Shortcuts > Taskbar menu. A list of the entries in the menu you get
/// when you right-click a free spot on the taskbar. Drag a row to change the order, edit a
/// name by double-clicking it, remove an entry with the cross, and add new ones below with a
/// name and an action from the same list as in Shortcuts. "Settings…" is always there.
final class TaskbarMenuEditorView: NSView, NSTableViewDataSource, NSTableViewDelegate, NSTextFieldDelegate {
    private static let dragType = NSPasteboard.PasteboardType("com.deskbar.taskbarmenu.row")
    private static let listWidth: CGFloat = 540
    private static let rowHeight: CGFloat = 30

    private let settings: TaskbarSettings
    private let tableView = NSTableView()
    private let scrollView = NSScrollView()
    private let nameField = NSTextField()
    private let actionPopup = NSPopUpButton()
    private let addButton = NSButton(title: "Add to menu", target: nil, action: nil)
    private let resetButton = NSButton(title: "Reset menu", target: nil, action: nil)
    private let addableActions = TaskbarClickActions.menuActions
    private var items: [TaskbarMenuItem] = []
    private var cancellables = Set<AnyCancellable>()

    init(settings: TaskbarSettings) {
        self.settings = settings
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        buildTable()
        buildLayout()

        settings.$taskbarMenuItems
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.items = value
                self?.tableView.reloadData()
            }
            .store(in: &cancellables)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Layout

    private func buildTable() {
        let columns: [(String, String, CGFloat)] = [
            ("handle", "", 26),
            ("name", "Name in the menu", 200),
            ("action", "What it does", 230),
            ("remove", "", 60)
        ]
        for (identifier, title, width) in columns {
            let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(identifier))
            column.title = title
            column.width = width
            column.minWidth = width
            column.maxWidth = width
            column.resizingMask = []
            tableView.addTableColumn(column)
        }
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = Self.rowHeight
        tableView.usesAlternatingRowBackgroundColors = true
        tableView.gridStyleMask = []
        tableView.intercellSpacing = NSSize(width: 4, height: 0)
        tableView.allowsEmptySelection = true
        tableView.allowsMultipleSelection = false
        tableView.focusRingType = .none
        tableView.registerForDraggedTypes([Self.dragType])
        tableView.setDraggingSourceOperationMask(.move, forLocal: true)
        tableView.draggingDestinationFeedbackStyle = .gap

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.hasVerticalScroller = true
        scrollView.borderType = .bezelBorder
        scrollView.documentView = tableView
    }

    private func buildLayout() {
        nameField.placeholderString = "Name, for example Log out"
        nameField.translatesAutoresizingMaskIntoConstraints = false
        nameField.target = self
        nameField.action = #selector(addClicked(_:))

        actionPopup.addItems(withTitles: addableActions.map { TaskbarClickActions.title(for: $0) })
        actionPopup.translatesAutoresizingMaskIntoConstraints = false

        addButton.bezelStyle = .rounded
        addButton.target = self
        addButton.action = #selector(addClicked(_:))

        resetButton.bezelStyle = .rounded
        resetButton.target = self
        resetButton.action = #selector(resetClicked(_:))

        let addLabel = NSTextField(labelWithString: "Add an entry:")
        addLabel.font = NSFont.systemFont(ofSize: 11)
        addLabel.textColor = .secondaryLabelColor

        let addRow = NSStackView(views: [nameField, actionPopup, addButton])
        addRow.orientation = .horizontal
        addRow.alignment = .centerY
        addRow.spacing = 8

        let hint = NSTextField(wrappingLabelWithString: "Drag a row to change the order. Double-click a name to rename it. \"Settings…\" is always in the menu.")
        hint.font = NSFont.systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor
        hint.preferredMaxLayoutWidth = Self.listWidth

        let stack = NSStackView(views: [scrollView, hint, addLabel, addRow, resetButton])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.setCustomSpacing(14, after: hint)
        stack.setCustomSpacing(4, after: addLabel)
        stack.setCustomSpacing(14, after: addRow)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            widthAnchor.constraint(equalToConstant: Self.listWidth),
            scrollView.widthAnchor.constraint(equalToConstant: Self.listWidth),
            scrollView.heightAnchor.constraint(equalToConstant: 200),
            nameField.widthAnchor.constraint(equalToConstant: 190),
            actionPopup.widthAnchor.constraint(equalToConstant: 220)
        ])
    }

    // MARK: Table

    func numberOfRows(in tableView: NSTableView) -> Int {
        items.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard items.indices.contains(row), let identifier = tableColumn?.identifier.rawValue else {
            return nil
        }
        let item = items[row]
        switch identifier {
        case "handle":
            let label = NSTextField(labelWithString: "≡")
            label.font = NSFont.systemFont(ofSize: 16)
            label.textColor = .tertiaryLabelColor
            label.alignment = .center
            return centered(label, horizontalInset: 0, fillsWidth: true)
        case "name":
            let field = NSTextField(string: item.name)
            field.isBordered = false
            field.drawsBackground = false
            field.focusRingType = .none
            field.font = NSFont.systemFont(ofSize: 13)
            field.isEditable = !item.isRequired
            field.lineBreakMode = .byTruncatingTail
            field.delegate = self
            return centered(field, horizontalInset: 2, fillsWidth: true)
        case "action":
            let label = NSTextField(labelWithString: TaskbarClickActions.title(for: item.action))
            label.textColor = .secondaryLabelColor
            label.lineBreakMode = .byTruncatingTail
            return centered(label, horizontalInset: 2, fillsWidth: true)
        case "remove":
            if item.isRequired {
                let label = NSTextField(labelWithString: "required")
                label.font = NSFont.systemFont(ofSize: 10)
                label.textColor = .tertiaryLabelColor
                label.alignment = .center
                return centered(label, horizontalInset: 0, fillsWidth: true)
            }
            let button = NSButton(title: "Remove", target: self, action: #selector(removeClicked(_:)))
            button.bezelStyle = .inline
            button.font = NSFont.systemFont(ofSize: 11)
            button.identifier = NSUserInterfaceItemIdentifier(item.id)
            return centered(button, horizontalInset: 0, fillsWidth: false)
        default:
            return nil
        }
    }

    private func centered(_ view: NSView, horizontalInset: CGFloat, fillsWidth: Bool) -> NSView {
        let container = NSView()
        view.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(view)
        var constraints = [
            view.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            view.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: horizontalInset)
        ]
        if fillsWidth {
            constraints.append(view.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -horizontalInset))
        }
        NSLayoutConstraint.activate(constraints)
        return container
    }

    // MARK: Editing

    func controlTextDidEndEditing(_ obj: Notification) {
        guard let field = obj.object as? NSTextField else {
            return
        }
        let row = tableView.row(for: field)
        guard items.indices.contains(row), !items[row].isRequired else {
            return
        }
        let name = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            field.stringValue = items[row].name
            return
        }
        guard name != items[row].name else {
            return
        }
        var next = items
        next[row].name = name
        settings.taskbarMenuItems = next
    }

    @objc
    private func addClicked(_ sender: Any?) {
        let index = actionPopup.indexOfSelectedItem
        guard addableActions.indices.contains(index) else {
            return
        }
        let action = addableActions[index]
        var name = nameField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty {
            name = TaskbarClickActions.title(for: action)
        }
        settings.taskbarMenuItems = items + [TaskbarMenuItem(name: name, action: action)]
        nameField.stringValue = ""
        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.tableView.numberOfRows > 0 else {
                return
            }
            self.tableView.scrollRowToVisible(self.tableView.numberOfRows - 1)
        }
    }

    @objc
    private func removeClicked(_ sender: NSButton) {
        guard let identifier = sender.identifier?.rawValue else {
            return
        }
        settings.taskbarMenuItems = items.filter { $0.id != identifier || $0.isRequired }
    }

    @objc
    private func resetClicked(_ sender: Any?) {
        settings.taskbarMenuItems = TaskbarMenuItem.defaultItems
    }

    // MARK: Drag and drop

    func tableView(_ tableView: NSTableView, pasteboardWriterForRow row: Int) -> NSPasteboardWriting? {
        let item = NSPasteboardItem()
        item.setString(String(row), forType: Self.dragType)
        return item
    }

    func tableView(
        _ tableView: NSTableView,
        validateDrop info: NSDraggingInfo,
        proposedRow row: Int,
        proposedDropOperation dropOperation: NSTableView.DropOperation
    ) -> NSDragOperation {
        if dropOperation == .on {
            tableView.setDropRow(row, dropOperation: .above)
        }
        return .move
    }

    func tableView(
        _ tableView: NSTableView,
        acceptDrop info: NSDraggingInfo,
        row: Int,
        dropOperation: NSTableView.DropOperation
    ) -> Bool {
        guard let text = info.draggingPasteboard.string(forType: Self.dragType),
              let source = Int(text),
              items.indices.contains(source) else {
            return false
        }
        var next = items
        let moved = next.remove(at: source)
        var destination = row
        if source < row {
            destination -= 1
        }
        next.insert(moved, at: max(0, min(destination, next.count)))
        settings.taskbarMenuItems = next
        return true
    }
}
