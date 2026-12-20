import AppKit

/// WinDock: the window for making or changing a Quick Command: name, icon, what it does,
/// the command itself and whether to ask first. Shown as a modal window, both from the
/// widget's "+" button and from Settings > Widgets.
final class QuickCommandEditor: NSObject {
    private let panel: NSPanel
    private let nameField = NSTextField(string: "")
    private let kindPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let targetView = NSTextView(frame: NSRect(x: 0, y: 0, width: 470, height: 96))
    private let targetScroll = NSScrollView()
    private let hintLabel = NSTextField(wrappingLabelWithString: "")
    private let chooseButton = NSButton(title: "Choose…", target: nil, action: nil)
    private let confirmCheckbox = NSButton(checkboxWithTitle: "Ask before running", target: nil, action: nil)
    private let outputCheckbox = NSButton(checkboxWithTitle: "Show the result in a window afterwards", target: nil, action: nil)
    private let saveButton = NSButton(title: "Save", target: nil, action: nil)
    private let cancelButton = NSButton(title: "Cancel", target: nil, action: nil)
    private var iconButtons: [(String, NSButton)] = []
    private var selectedIcon = QuickCommandIcons.defaultID
    private let original: QuickCommand?
    private var result: QuickCommand?

    init(command: QuickCommand?) {
        original = command
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 560),
            styleMask: [.titled],
            backing: .buffered,
            defer: true
        )
        super.init()
        if let command = command {
            selectedIcon = command.icon
        }
        buildContent()
        load(command)
    }

    /// Shows the window and returns the saved command, or nil if cancelled.
    func runModal() -> QuickCommand? {
        panel.center()
        NSApp.activate(ignoringOtherApps: true)
        NSApp.runModal(for: panel)
        panel.orderOut(nil)
        return result
    }

    // MARK: Layout

    private func buildContent() {
        panel.title = original == nil ? "New Quick Command" : "Edit Quick Command"
        panel.isReleasedWhenClosed = false

        nameField.placeholderString = "Name, shown as a tooltip"
        for kind in QuickCommandKind.allCases {
            kindPopup.addItem(withTitle: kind.title)
        }
        kindPopup.target = self
        kindPopup.action = #selector(kindChanged(_:))

        targetView.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        targetView.isRichText = false
        targetView.isAutomaticQuoteSubstitutionEnabled = false
        targetView.isAutomaticDashSubstitutionEnabled = false
        targetView.isAutomaticTextReplacementEnabled = false
        targetView.isAutomaticSpellingCorrectionEnabled = false
        targetView.isVerticallyResizable = true
        targetView.isHorizontallyResizable = false
        targetView.minSize = NSSize(width: 0, height: 96)
        targetView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        targetView.autoresizingMask = [.width]
        targetView.textContainer?.widthTracksTextView = true
        targetScroll.documentView = targetView
        targetScroll.hasVerticalScroller = true
        targetScroll.borderType = .bezelBorder
        targetScroll.translatesAutoresizingMaskIntoConstraints = false
        targetScroll.heightAnchor.constraint(equalToConstant: 96).isActive = true

        hintLabel.textColor = .secondaryLabelColor
        hintLabel.font = NSFont.systemFont(ofSize: 11)
        hintLabel.preferredMaxLayoutWidth = 470

        chooseButton.target = self
        chooseButton.action = #selector(chooseTarget(_:))

        saveButton.keyEquivalent = "\r"
        saveButton.target = self
        saveButton.action = #selector(save(_:))
        cancelButton.keyEquivalent = "\u{1b}"
        cancelButton.target = self
        cancelButton.action = #selector(cancel(_:))

        let iconGrid = makeIconGrid()

        let targetRow = NSStackView(views: [hintLabel])
        targetRow.orientation = .vertical
        targetRow.alignment = .leading

        let buttons = NSStackView(views: [chooseButton, NSView(), cancelButton, saveButton])
        buttons.orientation = .horizontal
        buttons.spacing = 8

        let stack = NSStackView(views: [
            captioned("Name", nameField),
            captioned("Icon", iconGrid),
            captioned("What it does", kindPopup),
            captioned("Command", targetScroll),
            targetRow,
            confirmCheckbox,
            outputCheckbox,
            buttons
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.setCustomSpacing(16, after: outputCheckbox)

        let content = NSView(frame: NSRect(x: 0, y: 0, width: 520, height: 560))
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 18),
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: content.bottomAnchor, constant: -18),
            nameField.widthAnchor.constraint(equalToConstant: 470),
            targetScroll.widthAnchor.constraint(equalToConstant: 470),
            buttons.widthAnchor.constraint(equalToConstant: 480)
        ])
        panel.contentView = content
        panel.setContentSize(NSSize(width: 520, height: 560))
    }

    private func captioned(_ title: String, _ view: NSView) -> NSView {
        let label = NSTextField(labelWithString: title)
        label.font = NSFont.boldSystemFont(ofSize: 12)
        let stack = NSStackView(views: [label, view])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 4
        return stack
    }

    private func makeIconGrid() -> NSView {
        let columns = 11
        var rows: [NSView] = []
        var index = 0
        let icons = QuickCommandIcons.all
        while index < icons.count {
            var buttons: [NSView] = []
            for definition in icons[index..<min(index + columns, icons.count)] {
                let button = NSButton()
                button.isBordered = false
                button.setButtonType(.momentaryChange)
                button.imagePosition = .imageOnly
                button.image = QuickCommandIcons.image(id: definition.id, size: 18)
                button.imageScaling = .scaleNone
                button.toolTip = definition.title
                button.wantsLayer = true
                button.layer?.cornerRadius = 6
                button.target = self
                button.action = #selector(iconChosen(_:))
                button.identifier = NSUserInterfaceItemIdentifier(definition.id)
                button.translatesAutoresizingMaskIntoConstraints = false
                button.widthAnchor.constraint(equalToConstant: 38).isActive = true
                button.heightAnchor.constraint(equalToConstant: 30).isActive = true
                iconButtons.append((definition.id, button))
                buttons.append(button)
            }
            let row = NSStackView(views: buttons)
            row.orientation = .horizontal
            row.spacing = 4
            rows.append(row)
            index += columns
        }
        let grid = NSStackView(views: rows)
        grid.orientation = .vertical
        grid.alignment = .leading
        grid.spacing = 4
        return grid
    }

    private func refreshIconSelection() {
        for (id, button) in iconButtons {
            let isSelected = id == selectedIcon
            button.layer?.backgroundColor = isSelected
                ? NSColor.controlAccentColor.withAlphaComponent(0.35).cgColor
                : NSColor.clear.cgColor
            button.contentTintColor = isSelected ? .labelColor : .secondaryLabelColor
        }
    }

    // MARK: State

    private var selectedKind: QuickCommandKind {
        let kinds = QuickCommandKind.allCases
        let index = max(0, min(kindPopup.indexOfSelectedItem, kinds.count - 1))
        return kinds[index]
    }

    private func load(_ command: QuickCommand?) {
        nameField.stringValue = command?.name ?? ""
        let kind = command?.kind ?? .shell
        if let index = QuickCommandKind.allCases.firstIndex(of: kind) {
            kindPopup.selectItem(at: index)
        }
        targetView.string = command?.target ?? ""
        confirmCheckbox.state = (command?.confirm ?? kind.runsCode) ? .on : .off
        outputCheckbox.state = (command?.showOutput ?? false) ? .on : .off
        refreshIconSelection()
        updateForKind()
    }

    private func updateForKind() {
        let kind = selectedKind
        hintLabel.stringValue = kind.hint
        chooseButton.isHidden = kind != .app
        confirmCheckbox.isHidden = !kind.runsCode
        outputCheckbox.isHidden = !kind.runsCode
    }

    // MARK: Actions

    @objc
    private func kindChanged(_ sender: Any?) {
        let kind = selectedKind
        confirmCheckbox.state = kind.runsCode ? .on : .off
        updateForKind()
    }

    @objc
    private func iconChosen(_ sender: NSButton) {
        if let id = sender.identifier?.rawValue {
            selectedIcon = id
            refreshIconSelection()
        }
    }

    @objc
    private func chooseTarget(_ sender: Any?) {
        let open = NSOpenPanel()
        open.canChooseFiles = true
        open.canChooseDirectories = true
        open.allowsMultipleSelection = false
        open.prompt = "Choose"
        guard open.runModal() == .OK, let url = open.url else {
            return
        }
        targetView.string = url.path
        if nameField.stringValue.isEmpty {
            nameField.stringValue = url.deletingPathExtension().lastPathComponent
        }
    }

    @objc
    private func save(_ sender: Any?) {
        let target = targetView.string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !target.isEmpty else {
            NSSound.beep()
            panel.makeFirstResponder(targetView)
            return
        }
        let kind = selectedKind
        var name = nameField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty {
            name = kind.shortTitle
        }
        result = QuickCommand(
            id: original?.id ?? UUID(),
            name: name,
            icon: selectedIcon,
            kind: kind,
            target: target,
            confirm: kind.runsCode && confirmCheckbox.state == .on,
            showOutput: kind.runsCode && outputCheckbox.state == .on
        )
        NSApp.stopModal()
    }

    @objc
    private func cancel(_ sender: Any?) {
        result = nil
        NSApp.stopModal()
    }
}
