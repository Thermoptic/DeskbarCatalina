import AppKit

/// WinDock: the sheet for adding or editing a Quick Folder (Settings > Launcher):
/// type (folder or smart folder), name, folder or search location, the smart search,
/// icon, how it opens, sort order and the optional "new items" badge.
final class QuickFolderEditor: NSObject {
    private let panel: NSPanel
    private let kindPopup = NSPopUpButton()
    private let nameField = NSTextField(string: "")
    private let pathTitle = NSTextField(labelWithString: "Folder:")
    private let pathLabel = NSTextField(labelWithString: "No folder chosen")
    private let chooseFolderButton = NSButton(title: "Choose…", target: nil, action: nil)
    private let fileKindPopup = NSPopUpButton()
    private let agePopup = NSPopUpButton()
    private let nameContainsField = NSTextField(string: "")
    private let iconPopup = NSPopUpButton()
    private let previewView = NSImageView()
    private let displayPopup = NSPopUpButton()
    private let sortPopup = NSPopUpButton()
    private let foldersFirstCheckbox = NSButton(checkboxWithTitle: "Folders first", target: nil, action: nil)
    private let badgeCheckbox = NSButton(checkboxWithTitle: "Show a badge with the number of new items", target: nil, action: nil)
    private let okButton = NSButton(title: "OK", target: nil, action: nil)
    private let cancelButton = NSButton(title: "Cancel", target: nil, action: nil)
    private var grid: NSGridView?
    /// Grid rows that only apply to smart folders.
    private var smartRows: [Int] = []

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
            contentRect: NSRect(x: 0, y: 0, width: 500, height: 470),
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

    private var selectedKind: QuickFolderKind {
        QuickFolderKind.allCases[max(0, min(kindPopup.indexOfSelectedItem, QuickFolderKind.allCases.count - 1))]
    }

    // MARK: Layout

    private func buildContent() {
        panel.title = folder == nil ? "Add Quick Folder" : "Edit Quick Folder"

        for kind in QuickFolderKind.allCases {
            kindPopup.addItem(withTitle: kind.title)
        }
        kindPopup.target = self
        kindPopup.action = #selector(kindChanged(_:))

        nameField.placeholderString = "Name"
        pathLabel.lineBreakMode = .byTruncatingMiddle
        pathLabel.textColor = .secondaryLabelColor
        pathLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        chooseFolderButton.target = self
        chooseFolderButton.action = #selector(chooseFolder(_:))

        for kind in SmartFileKind.allCases {
            fileKindPopup.addItem(withTitle: kind.title)
        }
        for age in SmartFileAge.allCases {
            agePopup.addItem(withTitle: age.title)
        }
        nameContainsField.placeholderString = "Optional, e.g. invoice"

        iconPopup.target = self
        iconPopup.action = #selector(iconChanged(_:))
        iconPopup.menu?.addItem(NSMenuItem(title: "Folder's own icon", action: nil, keyEquivalent: ""))
        for style in QuickFolderIcons.colorStyles {
            let item = NSMenuItem(title: style.title, action: nil, keyEquivalent: "")
            item.image = QuickFolderIcons.tintedFolder(style.color, size: 16)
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
        for order in QuickFolderSort.allCases {
            sortPopup.addItem(withTitle: order.title)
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
        let sortRow = NSStackView(views: [sortPopup, foldersFirstCheckbox])
        sortRow.orientation = .horizontal
        sortRow.spacing = 12

        let rows: [[NSView]] = [
            [label("Type:"), kindPopup],
            [label("Name:"), nameField],
            [pathTitle, folderRow],
            [label("Find:"), fileKindPopup],
            [label("Changed:"), agePopup],
            [label("Name contains:"), nameContainsField],
            [label("Icon:"), iconRow],
            [label("Show as:"), displayPopup],
            [label("Sort by:"), sortRow],
            [NSGridCell.emptyContentView, badgeCheckbox]
        ]
        smartRows = [3, 4, 5]
        let grid = NSGridView(views: rows)
        grid.rowSpacing = 12
        grid.columnSpacing = 10
        grid.column(at: 0).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline
        grid.translatesAutoresizingMaskIntoConstraints = false
        self.grid = grid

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
            nameField.widthAnchor.constraint(equalToConstant: 320),
            nameContainsField.widthAnchor.constraint(equalToConstant: 320),
            folderRow.widthAnchor.constraint(equalToConstant: 320),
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
        let source = folder
        kindPopup.selectItem(at: QuickFolderKind.allCases.firstIndex(of: source?.kind ?? .folder) ?? 0)
        nameField.stringValue = source?.name ?? ""
        displayPopup.selectItem(at: QuickFolderDisplay.allCases.firstIndex(of: source?.display ?? .list) ?? 0)
        sortPopup.selectItem(at: QuickFolderSort.allCases.firstIndex(of: source?.sortOrder ?? .name) ?? 0)
        foldersFirstCheckbox.state = (source?.foldersFirst ?? true) ? .on : .off
        badgeCheckbox.state = (source?.showBadge ?? false) ? .on : .off
        let smart = source?.smart ?? SmartFolderCriteria()
        fileKindPopup.selectItem(at: SmartFileKind.allCases.firstIndex(of: smart.fileKind) ?? 0)
        agePopup.selectItem(at: SmartFileAge.allCases.firstIndex(of: smart.changedWithin) ?? 0)
        nameContainsField.stringValue = smart.nameContains
        iconPopup.selectItem(at: iconStyleIDs.firstIndex(of: iconStyle) ?? 1)
        updateKindRows()
        updatePath()
        updatePreview()
    }

    private func updateKindRows() {
        let isSmart = selectedKind == .smart
        if let grid = grid {
            for row in smartRows {
                grid.row(at: row).isHidden = !isSmart
            }
        }
        pathTitle.stringValue = isSmart ? "Search in:" : "Folder:"
        if isSmart && path == nil {
            path = NSHomeDirectory()
        }
    }

    private func updatePath() {
        pathLabel.stringValue = path ?? "No folder chosen"
        pathLabel.toolTip = path
    }

    private func updatePreview() {
        var draft = QuickFolder(
            id: "preview",
            name: nameField.stringValue,
            path: path ?? NSHomeDirectory(),
            iconStyle: iconStyle,
            customIconPath: customIconPath,
            display: .list
        )
        draft.kind = selectedKind
        previewView.image = QuickFolderIcons.image(for: draft)
    }

    // MARK: Actions

    @objc
    private func kindChanged(_ sender: Any?) {
        updateKindRows()
        updatePath()
        updatePreview()
    }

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
            self.updatePath()
            if self.nameField.stringValue.trimmingCharacters(in: .whitespaces).isEmpty {
                self.nameField.stringValue = self.selectedKind == .smart ? "Smart Folder" : url.lastPathComponent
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
        let kind = selectedKind
        let trimmed = nameField.stringValue.trimmingCharacters(in: .whitespaces)
        let fallbackName = kind == .smart ? "Smart Folder" : (path as NSString).lastPathComponent
        var result = QuickFolder(
            id: folder?.id ?? UUID().uuidString,
            name: trimmed.isEmpty ? fallbackName : trimmed,
            path: path,
            iconStyle: iconStyle,
            customIconPath: iconStyle == "custom" ? customIconPath : nil,
            display: QuickFolderDisplay.allCases[max(0, min(displayPopup.indexOfSelectedItem, QuickFolderDisplay.allCases.count - 1))]
        )
        result.kind = kind
        result.sortOrder = QuickFolderSort.allCases[max(0, min(sortPopup.indexOfSelectedItem, QuickFolderSort.allCases.count - 1))]
        result.foldersFirst = foldersFirstCheckbox.state == .on
        result.showBadge = badgeCheckbox.state == .on
        // Badge counts from when it was turned on (or the folder was last opened).
        if result.showBadge {
            result.lastOpened = (folder?.showBadge == true ? folder?.lastOpened : nil) ?? Date()
        }
        var smart = SmartFolderCriteria()
        smart.fileKind = SmartFileKind.allCases[max(0, min(fileKindPopup.indexOfSelectedItem, SmartFileKind.allCases.count - 1))]
        smart.changedWithin = SmartFileAge.allCases[max(0, min(agePopup.indexOfSelectedItem, SmartFileAge.allCases.count - 1))]
        smart.nameContains = nameContainsField.stringValue.trimmingCharacters(in: .whitespaces)
        result.smart = smart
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
