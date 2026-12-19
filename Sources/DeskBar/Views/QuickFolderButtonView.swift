import AppKit

/// WinDock: a Quick Folder in the launcher zone. A click opens the folder as a list, a
/// stack (grid) or in Finder, as set for that folder; a right-click has quick options.
final class QuickFolderButtonView: NSView {
    static let buttonWidth: CGFloat = 32

    private let folder: QuickFolder
    private let settings: TaskbarSettings
    private let iconView = NSImageView()
    private var trackingAreaRef: NSTrackingArea?
    private var isHovered = false {
        didSet {
            layer?.backgroundColor = resolvedCGColor(isHovered ? TaskbarTheme.subtleFill(0.1) : NSColor.clear)
        }
    }

    init(folder: QuickFolder, settings: TaskbarSettings) {
        self.folder = folder
        self.settings = settings
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 6
        toolTip = folder.name

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.image = QuickFolderIcons.image(for: folder)
        addSubview(iconView)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: Self.buttonWidth),
            heightAnchor.constraint(equalToConstant: 32),
            iconView.centerXAnchor.constraint(equalTo: centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 26),
            iconView.heightAnchor.constraint(equalToConstant: 26)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: Self.buttonWidth, height: 32)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingAreaRef = trackingAreaRef {
            removeTrackingArea(trackingAreaRef)
        }
        let area = NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingAreaRef = area
    }

    override func mouseEntered(with event: NSEvent) {
        isHovered = true
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
    }

    override func mouseDown(with event: NSEvent) {
        isHovered = false
        switch folder.display {
        case .folder:
            NSWorkspace.shared.open(folder.url)
        case .list:
            FolderContentsMenu.shared.showList(of: folder.url, title: folder.name, from: self)
        case .stack:
            FolderContentsMenu.shared.showStack(of: folder.url, title: folder.name, from: self)
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        isHovered = false
        let menu = NSMenu()
        menu.autoenablesItems = false

        let header = NSMenuItem(title: folder.name, action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        let showAs = NSMenuItem(title: "Show as", action: nil, keyEquivalent: "")
        let showAsMenu = NSMenu()
        for display in QuickFolderDisplay.allCases {
            let item = NSMenuItem(title: display.title, action: #selector(changeDisplay(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = display.rawValue
            item.state = display == folder.display ? .on : .off
            showAsMenu.addItem(item)
        }
        showAs.submenu = showAsMenu
        menu.addItem(showAs)

        let open = NSMenuItem(title: "Open in Finder", action: #selector(openInFinder(_:)), keyEquivalent: "")
        open.target = self
        menu.addItem(open)

        menu.addItem(.separator())
        let edit = NSMenuItem(title: "Edit in Settings…", action: #selector(openSettings(_:)), keyEquivalent: "")
        edit.target = self
        menu.addItem(edit)
        let remove = NSMenuItem(title: "Remove from Launcher", action: #selector(removeFolder(_:)), keyEquivalent: "")
        remove.target = self
        menu.addItem(remove)

        _ = menu.popUp(positioning: nil, at: NSPoint(x: 0, y: bounds.height + 4), in: self)
    }

    @objc
    private func changeDisplay(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let display = QuickFolderDisplay(rawValue: raw),
              let index = settings.quickFolders.firstIndex(where: { $0.id == folder.id }) else {
            return
        }
        settings.quickFolders[index].display = display
    }

    @objc
    private func openInFinder(_ sender: Any?) {
        NSWorkspace.shared.open(folder.url)
    }

    @objc
    private func openSettings(_ sender: Any?) {
        TaskbarClickActions.openSettingsHandler?()
    }

    @objc
    private func removeFolder(_ sender: Any?) {
        settings.quickFolders.removeAll { $0.id == folder.id }
    }
}

/// WinDock: menus that show a folder's contents, as a list (with submenus for subfolders,
/// filled when opened) or as a stack (a grid of large icons). Shared by all Quick Folders.
final class FolderContentsMenu: NSObject, NSMenuDelegate {
    static let shared = FolderContentsMenu()

    private static let maxListItems = 80
    private static let maxStackItems = 25
    private static let stackColumns = 5
    private static let stackCell = NSSize(width: 86, height: 84)

    private var submenuFolders: [ObjectIdentifier: URL] = [:]
    private var stackURLs: [URL] = []
    private weak var activeStackMenu: NSMenu?

    // MARK: Folder contents

    /// Visible items, sorted by name the way Finder sorts them.
    static func contents(of url: URL) -> [URL] {
        let keys: [URLResourceKey] = [.isDirectoryKey, .isPackageKey]
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        return urls.sorted {
            $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending
        }
    }

    /// A real folder (not an app or other package).
    static func isFolder(_ url: URL) -> Bool {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
        return values?.isDirectory == true && values?.isPackage != true
    }

    // MARK: List

    func showList(of url: URL, title: String, from view: NSView) {
        submenuFolders.removeAll()
        let menu = NSMenu(title: title)
        menu.autoenablesItems = false
        menu.addItem(Self.header(title))
        fill(menu, with: url)
        menu.addItem(.separator())
        menu.addItem(openInFinderItem(url))
        _ = menu.popUp(positioning: nil, at: NSPoint(x: 0, y: view.bounds.height + 4), in: view)
    }

    private func fill(_ menu: NSMenu, with url: URL) {
        let items = Self.contents(of: url)
        if items.isEmpty {
            let empty = NSMenuItem(title: "Empty folder", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        }
        for item in items.prefix(Self.maxListItems) {
            let menuItem = NSMenuItem(title: item.lastPathComponent, action: #selector(openItem(_:)), keyEquivalent: "")
            menuItem.target = self
            menuItem.representedObject = item
            let icon = NSWorkspace.shared.icon(forFile: item.path)
            icon.size = NSSize(width: 16, height: 16)
            menuItem.image = icon
            if Self.isFolder(item) {
                let submenu = NSMenu(title: item.lastPathComponent)
                submenu.autoenablesItems = false
                submenu.delegate = self
                submenuFolders[ObjectIdentifier(submenu)] = item
                menuItem.submenu = submenu
            }
            menu.addItem(menuItem)
        }
        if items.count > Self.maxListItems {
            let more = NSMenuItem(title: "\(items.count - Self.maxListItems) more…", action: #selector(openItem(_:)), keyEquivalent: "")
            more.target = self
            more.representedObject = url
            menu.addItem(more)
        }
    }

    /// Fills a subfolder's submenu the first time it opens.
    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu.items.isEmpty, let url = submenuFolders[ObjectIdentifier(menu)] else {
            return
        }
        fill(menu, with: url)
        menu.addItem(.separator())
        menu.addItem(openInFinderItem(url))
    }

    // MARK: Stack

    func showStack(of url: URL, title: String, from view: NSView) {
        let all = Self.contents(of: url)
        let items = Array(all.prefix(Self.maxStackItems))
        let menu = NSMenu(title: title)
        menu.autoenablesItems = false
        menu.addItem(Self.header(title))

        if items.isEmpty {
            let empty = NSMenuItem(title: "Empty folder", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        } else {
            let columns = max(1, min(Self.stackColumns, items.count))
            let rows = (items.count + columns - 1) / columns
            let padding: CGFloat = 10
            let cell = Self.stackCell
            let gridHeight = CGFloat(rows) * cell.height + padding * 2
            let grid = NSView(frame: NSRect(x: 0, y: 0, width: CGFloat(columns) * cell.width + padding * 2, height: gridHeight))

            for (index, item) in items.enumerated() {
                let column = index % columns
                let row = index / columns
                let frame = NSRect(
                    x: padding + CGFloat(column) * cell.width,
                    y: gridHeight - padding - CGFloat(row + 1) * cell.height,
                    width: cell.width,
                    height: cell.height
                )
                let button = NSButton(frame: frame)
                button.isBordered = false
                button.bezelStyle = .regularSquare
                button.imagePosition = .imageAbove
                let icon = NSWorkspace.shared.icon(forFile: item.path)
                icon.size = NSSize(width: 48, height: 48)
                button.image = icon
                button.title = item.lastPathComponent
                button.font = NSFont.systemFont(ofSize: 11)
                button.cell?.lineBreakMode = .byTruncatingMiddle
                button.toolTip = item.lastPathComponent
                button.tag = index
                button.target = self
                button.action = #selector(openStackItem(_:))
                grid.addSubview(button)
            }

            let gridItem = NSMenuItem()
            gridItem.view = grid
            menu.addItem(gridItem)

            if all.count > items.count {
                let more = NSMenuItem(title: "\(all.count - items.count) more in Finder…", action: #selector(openItem(_:)), keyEquivalent: "")
                more.target = self
                more.representedObject = url
                menu.addItem(more)
            }
        }

        menu.addItem(.separator())
        menu.addItem(openInFinderItem(url))
        stackURLs = items
        activeStackMenu = menu
        _ = menu.popUp(positioning: nil, at: NSPoint(x: 0, y: view.bounds.height + 4), in: view)
    }

    // MARK: Actions

    @objc
    private func openItem(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    @objc
    private func openStackItem(_ sender: NSButton) {
        activeStackMenu?.cancelTracking()
        guard stackURLs.indices.contains(sender.tag) else {
            return
        }
        NSWorkspace.shared.open(stackURLs[sender.tag])
    }

    private func openInFinderItem(_ url: URL) -> NSMenuItem {
        let item = NSMenuItem(title: "Open in Finder", action: #selector(openItem(_:)), keyEquivalent: "")
        item.target = self
        item.representedObject = url
        return item
    }

    private static func header(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }
}
