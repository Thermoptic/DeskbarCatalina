import AppKit

/// WinDock: the sheet for adding or editing a Quick Folder (Settings > Launcher):
/// name, folder, icon (coloured folder, the folder's own icon, or a custom image) and
/// how it opens (list, stack or folder).
final class QuickFolderEditor: NSObject {
    private let panel: NSPanel
    private let nameField = NSTextField(string: "")
    private let pathLabel = NSTextField(labelWithString: "No folder chosen")
    private let chooseFolderButton = NSButton(title: "Choose…", target: nil, action: nil)
    private let iconPopup = NSPopUpButton()
    private let previewView = NSImageView()
    private let displayPopup = NSPopUpButton()
    private let okButton = NSButton(title: "OK", target: nil, action: nil)
    private let cancelButton = NSButton(title: "Cancel", target: nil, action: nil)

    private var folder: QuickFolder?
    private var path: String?
    private var iconStyle = "blue"
    private var customIconPath: String?
    private var completion: ((QuickFolder?) -> Void)?
    private weak var parentWindow: NSWindow?

    /// Icon popup order: own icon, colours, custom image.
    private var iconStyleIDs: [String] {
        ["system"] + QuickFolderIcons.colorStyles.map { $0.id } + ["custom"]
    }

    init(folder: QuickFolder?) {
        self.folder = folder
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 250),
            styleMask: [.titled],
            backing: .buffered,
            defer: true
        )
        super.init()
        if let folder = folder {
            path = folder.path
            iconStyle = folder.iconStyle
            customIconPath = folder.customIconPath
        }
        buildContent()
        load()
    }

    func begin(on window: NSWindow, completion: @escaping (QuickFolder?) -> Void) {
        self.completion = completion
        parentWindow = window
        window.beginSheet(panel, completionHandler: nil)
    }

    // MARK: Layout

    private func buildContent() {
        panel.title = folder == nil ? "Add Quick Folder" : "Edit Quick Folder"

        nameField.placeholderString = "Name"
        pathLabel.lineBreakMode = .byTruncatingMiddle
        pathLabel.textColor = .secondaryLabelColor
        pathLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        chooseFolderButton.target = self
        chooseFolderButton.action = #selector(chooseFolder(_:))

        iconPopup.target = self
        iconPopup.action = #selector(iconChanged(_:))
        let ownIcon = NSMenuItem(title: "Folder's own icon", action: nil, keyEquivalent: "")
        iconPopup.menu?.addItem(ownIcon)
        for style in QuickFolderIcons.colorStyles {
            let item = NSMenuItem(title: style.title, action: nil, keyEquivalent: "")
            let image = QuickFolderIcons.tintedFolder(style.color, size: 16)
            item.image = image
            iconPopup.menu?.addItem(item)
        }
        iconPopup.menu?.addItem(NSMenuItem(title: "Custom image…", action: nil, keyEquivalent: ""))

        previewView.imageScaling = .scaleProportionallyUpOrDown
        previewView.translatesAutoresizingMaskIntoConstraints = false
        previewView.widthAnchor.constraint(equalToConstant: 32).isActive = true
        previewView.heightAnchor.constraint(equalToConstant: 32).isActive = true

        for display in QuickFolderDisplay.allCases {
            displayPopup.addItem(withTitle: display.title)
        }

        okButton.keyEquivalent = "\r"
        okButton.target = self
        okButton.action = #selector(confirm(_:))
        cancelButton.keyEquivalent = "\u{1b}"
        cancelButton.target = self
        cancelButton.action = #selector(cancel(_:))

        let folderRow = NSStackView(views: [pathLabel, chooseFolderButton])
        folderRow.orientation = .horizontal
        folderRow.spacing = 8
        let iconRow = NSStackView(views: [iconPopup, previewView])
        iconRow.orientation = .horizontal
        iconRow.spacing = 10

        let grid = NSGridView(views: [
            [label("Name:"), nameField],
            [label("Folder:"), folderRow],
            [label("Icon:"), iconRow],
            [label("Show as:"), displayPopup]
        ])
        grid.rowSpacing = 12
        grid.columnSpacing = 10
        grid.column(at: 0).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline
        grid.translatesAutoresizingMaskIntoConstraints = false

        let buttons = NSStackView(views: [cancelButton, okButton])
        buttons.orientation = .horizontal
        buttons.spacing = 10
        buttons.translatesAutoresizingMaskIntoConstraints = false

        let content = NSView()
        content.addSubview(grid)
        content.addSubview(buttons)
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: content.topAnchor, constant: 20),
            grid.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            grid.trailingAnchor.constraint(lessThanOrEqualTo: content.trailingAnchor, constant: -20),
            nameField.widthAnchor.constraint(equalToConstant: 300),
            folderRow.widthAnchor.constraint(equalToConstant: 300),
            buttons.topAnchor.constraint(greaterThanOrEqualTo: grid.bottomAnchor, constant: 20),
            buttons.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            buttons.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -20),
            okButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 80),
            cancelButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 80)
        ])
        panel.contentView = content
    }

    private func label(_ text: String) -> NSTextField {
        NSTextField(labelWithString: text)
    }

    private func load() {
        if let folder = folder {
            nameField.stringValue = folder.name
            displayPopup.selectItem(at: QuickFolderDisplay.allCases.firstIndex(of: folder.display) ?? 0)
        } else {
            displayPopup.selectItem(at: 0)
        }
        pathLabel.stringValue = path ?? "No folder chosen"
        pathLabel.toolTip = path
        iconPopup.selectItem(at: iconStyleIDs.firstIndex(of: iconStyle) ?? 1)
        updatePreview()
    }

    private func updatePreview() {
        let draft = QuickFolder(
            id: "preview",
            name: nameField.stringValue,
            path: path ?? NSHomeDirectory(),
            iconStyle: iconStyle,
            customIconPath: customIconPath,
            display: .list
        )
        previewView.image = QuickFolderIcons.image(for: draft)
    }

    // MARK: Actions

    @objc
    private func chooseFolder(_ sender: Any?) {
        let openPanel = NSOpenPanel()
        openPanel.canChooseDirectories = true
        openPanel.canChooseFiles = false
        openPanel.allowsMultipleSelection = false
        openPanel.prompt = "Choose"
        if let path = path {
            openPanel.directoryURL = URL(fileURLWithPath: path)
        }
        openPanel.beginSheetModal(for: panel) { [weak self] response in
            guard let self = self, response == .OK, let url = openPanel.url else {
                return
            }
            self.path = url.path
            self.pathLabel.stringValue = url.path
            self.pathLabel.toolTip = url.path
            if self.nameField.stringValue.trimmingCharacters(in: .whitespaces).isEmpty {
                self.nameField.stringValue = url.lastPathComponent
            }
            self.updatePreview()
        }
    }

    @objc
    private func iconChanged(_ sender: NSPopUpButton) {
        let index = sender.indexOfSelectedItem
        guard iconStyleIDs.indices.contains(index) else {
            return
        }
        let style = iconStyleIDs[index]
        guard style == "custom" else {
            iconStyle = style
            updatePreview()
            return
        }

        let openPanel = NSOpenPanel()
        openPanel.canChooseFiles = true
        openPanel.canChooseDirectories = false
        openPanel.allowsMultipleSelection = false
        openPanel.allowedFileTypes = ["png", "jpg", "jpeg", "icns", "tif", "tiff", "gif", "pdf"]
        openPanel.prompt = "Use Image"
        openPanel.beginSheetModal(for: panel) { [weak self] response in
            guard let self = self else {
                return
            }
            if response == .OK, let url = openPanel.url, NSImage(contentsOf: url) != nil {
                self.iconStyle = "custom"
                self.customIconPath = url.path
            }
            self.iconPopup.selectItem(at: self.iconStyleIDs.firstIndex(of: self.iconStyle) ?? 1)
            self.updatePreview()
        }
    }

    @objc
    private func confirm(_ sender: Any?) {
        guard let path = path else {
            NSSound.beep()
            return
        }
        let trimmed = nameField.stringValue.trimmingCharacters(in: .whitespaces)
        let displayIndex = max(0, displayPopup.indexOfSelectedItem)
        let result = QuickFolder(
            id: folder?.id ?? UUID().uuidString,
            name: trimmed.isEmpty ? (path as NSString).lastPathComponent : trimmed,
            path: path,
            iconStyle: iconStyle,
            customIconPath: iconStyle == "custom" ? customIconPath : nil,
            display: QuickFolderDisplay.allCases[min(displayIndex, QuickFolderDisplay.allCases.count - 1)]
        )
        finish(result)
    }

    @objc
    private func cancel(_ sender: Any?) {
        finish(nil)
    }

    private func finish(_ result: QuickFolder?) {
        parentWindow?.endSheet(panel)
        panel.orderOut(nil)
        let completion = self.completion
        self.completion = nil
        completion?(result)
    }
}
