import AppKit
import Combine

/// WinDock: the rows of the two "Quick commands" boxes in Settings > Widgets.
final class QuickCommandSettingsPanel: NSObject {
    private let settings = QuickCommandSettings.shared
    private var handlers: [ObjectIdentifier: (NSControl) -> Void] = [:]
    private let listStack = NSStackView()
    private let presetPopup = NSPopUpButton(frame: .zero, pullsDown: true)
    private var cancellables = Set<AnyCancellable>()

    override init() {
        super.init()
        listStack.orientation = .vertical
        listStack.alignment = .leading
        listStack.spacing = 6
        listStack.translatesAutoresizingMaskIntoConstraints = false

        presetPopup.addItem(withTitle: "Add an example…")
        for preset in QuickCommandPresets.all {
            presetPopup.addItem(withTitle: preset.name)
        }
        presetPopup.target = self
        presetPopup.action = #selector(presetChosen(_:))

        settings.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    self?.reloadList()
                }
            }
            .store(in: &cancellables)
        reloadList()
    }

    // MARK: Row groups

    var widgetRows: [NSView] {
        [
            checkbox("Show the quick commands widget", settings.showWidget) { [weak self] value in
                self?.settings.showWidget = value
            },
            checkbox("Fold in after running a command", settings.collapseAfterUse) { [weak self] value in
                self?.settings.collapseAfterUse = value
            },
            WidgetTintRow(widget: .quickCommands),
            checkbox("Show the name next to each icon", settings.showNames) { [weak self] value in
                self?.settings.showNames = value
            },
            note("A row of buttons you make yourself, next to the screen capture buttons. Collapse it to one lightning-bolt button with the arrow. Right-click a button to run, edit, move or remove it. The bar shows the first 12 commands; the rest are in the right-click menu.")
        ]
    }

    var commandRows: [NSView] {
        let addButton = NSButton(title: "New command…", target: self, action: #selector(addCommand(_:)))
        let buttons = NSStackView(views: [addButton, presetPopup])
        buttons.orientation = .horizontal
        buttons.spacing = 10
        return [
            listStack,
            buttons,
            note("A command can open an app, file or folder, open a web address, run a shell command or an AppleScript, or paste a piece of text. Commands that run code ask first, unless you turn that off for the command.")
        ]
    }

    // MARK: List

    private func reloadList() {
        for view in listStack.arrangedSubviews {
            listStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        if settings.commands.isEmpty {
            let empty = NSTextField(labelWithString: "No commands yet. Make one, or add an example to start from.")
            empty.textColor = .secondaryLabelColor
            listStack.addArrangedSubview(empty)
            return
        }
        for command in settings.commands {
            listStack.addArrangedSubview(makeRow(for: command))
        }
    }

    private func makeRow(for command: QuickCommand) -> NSView {
        let icon = NSImageView()
        icon.image = QuickCommandIcons.image(id: command.icon, size: 18)
        icon.contentTintColor = .labelColor
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.widthAnchor.constraint(equalToConstant: 22).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 22).isActive = true

        let name = NSTextField(labelWithString: command.name)
        name.font = NSFont.boldSystemFont(ofSize: 12)
        name.lineBreakMode = .byTruncatingTail
        name.translatesAutoresizingMaskIntoConstraints = false
        name.widthAnchor.constraint(equalToConstant: 130).isActive = true

        let kind = NSTextField(labelWithString: command.kind.shortTitle)
        kind.textColor = .secondaryLabelColor
        kind.font = NSFont.systemFont(ofSize: 11)
        kind.translatesAutoresizingMaskIntoConstraints = false
        kind.widthAnchor.constraint(equalToConstant: 80).isActive = true

        let up = smallButton("↑", "Move up") { [weak self] in
            self?.settings.move(command, by: -1)
        }
        let down = smallButton("↓", "Move down") { [weak self] in
            self?.settings.move(command, by: 1)
        }
        let edit = smallButton("Edit…", "Edit this command") { [weak self] in
            self?.edit(command)
        }
        let run = smallButton("Run", "Run this command now") { [weak self] in
            self?.runNow(command)
        }
        let remove = smallButton("Remove", "Delete this command") { [weak self] in
            self?.settings.remove(command)
        }

        let row = NSStackView(views: [icon, name, kind, up, down, run, edit, remove])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 6
        return row
    }

    private func smallButton(_ title: String, _ tooltip: String, _ action: @escaping () -> Void) -> NSButton {
        let button = NSButton(title: title, target: self, action: #selector(controlChanged(_:)))
        button.bezelStyle = .rounded
        button.controlSize = .small
        button.font = NSFont.systemFont(ofSize: 11)
        button.toolTip = tooltip
        handlers[ObjectIdentifier(button)] = { _ in
            action()
        }
        return button
    }

    // MARK: Actions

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

    private func runNow(_ command: QuickCommand) {
        guard let anchor = NSApp.keyWindow?.contentView else {
            return
        }
        QuickCommandRunner.shared.run(command, anchor: anchor)
    }

    @objc
    private func presetChosen(_ sender: NSPopUpButton) {
        let index = sender.indexOfSelectedItem - 1
        let presets = QuickCommandPresets.all
        guard presets.indices.contains(index) else {
            return
        }
        settings.commands.append(presets[index])
    }

    // MARK: Builders

    private func checkbox(_ title: String, _ isOn: Bool, _ onChange: @escaping (Bool) -> Void) -> NSView {
        let button = NSButton(checkboxWithTitle: title, target: self, action: #selector(controlChanged(_:)))
        button.state = isOn ? .on : .off
        button.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        handlers[ObjectIdentifier(button)] = { control in
            if let button = control as? NSButton {
                onChange(button.state == .on)
            }
        }
        let row = NSStackView(views: [button])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.distribution = .fill
        return row
    }

    private func note(_ text: String) -> NSView {
        let label = NSTextField(wrappingLabelWithString: text)
        label.textColor = .secondaryLabelColor
        label.preferredMaxLayoutWidth = 500
        return label
    }

    @objc
    private func controlChanged(_ sender: NSControl) {
        handlers[ObjectIdentifier(sender)]?(sender)
    }
}
