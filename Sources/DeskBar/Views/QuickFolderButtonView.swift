import AppKit

/// WinDock: a Quick Folder in the launcher zone.
/// - Click: opens the folder as a list, a stack (grid) or in Finder, as set for it.
/// - Right-click: quick options.
/// - Drop files on it: moves them into the folder (copies across disks; Option = copy).
/// - Optional badge: items added since the folder was last opened.
/// - Smart folders show live Spotlight results instead of a folder's contents.
final class QuickFolderButtonView: NSView {
    static let buttonWidth: CGFloat = 32
    private static let maxSmartResults = 200

    private let folder: QuickFolder
    private let settings: TaskbarSettings
    private let iconView = NSImageView()
    private let badgeView = NSTextField(labelWithString: "")
    private var trackingAreaRef: NSTrackingArea?
    private var watcher: DispatchSourceFileSystemObject?
    private var smartQuery: NSMetadataQuery?
    private var smartResults: [URL] = []
    private var isHovered = false {
        didSet { updateBackground() }
    }
    private var isDropTarget = false {
        didSet { updateBackground() }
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

        badgeView.translatesAutoresizingMaskIntoConstraints = false
        badgeView.font = NSFont.boldSystemFont(ofSize: 9)
        badgeView.textColor = .white
        badgeView.alignment = .center
        badgeView.wantsLayer = true
        badgeView.drawsBackground = false
        badgeView.layer?.backgroundColor = NSColor.systemRed.cgColor
        badgeView.layer?.cornerRadius = 7
        badgeView.isHidden = true
        addSubview(badgeView)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: Self.buttonWidth),
            heightAnchor.constraint(equalToConstant: 32),
            iconView.centerXAnchor.constraint(equalTo: centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 26),
            iconView.heightAnchor.constraint(equalToConstant: 26),
            badgeView.topAnchor.constraint(equalTo: topAnchor, constant: 1),
            badgeView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: 1),
            badgeView.heightAnchor.constraint(equalToConstant: 14),
            badgeView.widthAnchor.constraint(greaterThanOrEqualToConstant: 14)
        ])

        if folder.kind == .folder {
            registerForDraggedTypes([.fileURL])
            startWatchingFolder()
        } else {
            startSmartQuery()
        }
        updateBadge()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        watcher?.cancel()
        smartQuery?.stop()
        NotificationCenter.default.removeObserver(self)
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: Self.buttonWidth, height: 32)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    // MARK: Contents

    /// The items to show, sorted as set for this folder.
    private func items() -> [URL] {
        let raw: [URL]
        if folder.kind == .smart {
            raw = smartResults
        } else {
            raw = FolderContentsMenu.listing(of: folder.url)
        }
        return QuickFolderSorter.sort(raw, by: folder.sortOrder, foldersFirst: folder.foldersFirst)
    }

    private func startWatchingFolder() {
        let descriptor = Darwin.open(folder.path, O_EVTONLY)
        guard descriptor >= 0 else {
            return
        }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor,
            eventMask: [.write, .rename, .delete],
            queue: DispatchQueue.main
        )
        source.setEventHandler { [weak self] in
            self?.updateBadge()
        }
        source.setCancelHandler {
            Darwin.close(descriptor)
        }
        source.resume()
        watcher = source
    }

    /// Spotlight search for a smart folder; results stay live while the button exists.
    private func startSmartQuery() {
        let query = NSMetadataQuery()
        var predicates: [NSPredicate] = [
            NSPredicate(format: "%K != %@", "kMDItemContentType", "public.folder")
        ]
        let types = folder.smart.fileKind.contentTypes
        if !types.isEmpty {
            predicates.append(NSCompoundPredicate(orPredicateWithSubpredicates: types.map {
                NSPredicate(format: "%K == %@", "kMDItemContentTypeTree", $0)
            }))
        }
        if let cutoff = folder.smart.changedWithin.cutoff {
            predicates.append(NSPredicate(format: "%K >= %@", "kMDItemFSContentChangeDate", cutoff as NSDate))
        }
        let text = folder.smart.nameContains.trimmingCharacters(in: .whitespaces)
        if !text.isEmpty {
            predicates.append(NSPredicate(format: "%K LIKE[cd] %@", NSMetadataItemFSNameKey, "*\(text)*"))
        }
        query.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
        query.searchScopes = [folder.url]
        query.sortDescriptors = [NSSortDescriptor(key: "kMDItemFSContentChangeDate", ascending: false)]

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(smartQueryChanged(_:)), name: .NSMetadataQueryDidFinishGathering, object: query)
        center.addObserver(self, selector: #selector(smartQueryChanged(_:)), name: .NSMetadataQueryDidUpdate, object: query)
        smartQuery = query
        query.start()
    }

    @objc
    private func smartQueryChanged(_ notification: Notification) {
        guard let query = smartQuery else {
            return
        }
        query.disableUpdates()
        var urls: [URL] = []
        let count = min(query.resultCount, Self.maxSmartResults)
        for index in 0..<count {
            if let item = query.result(at: index) as? NSMetadataItem,
               let path = item.value(forAttribute: NSMetadataItemPathKey) as? String {
                urls.append(URL(fileURLWithPath: path))
            }
        }
        query.enableUpdates()
        smartResults = urls
        updateBadge()
    }

    // MARK: Badge

    private func updateBadge() {
        guard folder.showBadge else {
            badgeView.isHidden = true
            return
        }
        let since = folder.lastOpened ?? Date()
        let raw = folder.kind == .smart ? smartResults : FolderContentsMenu.listing(of: folder.url)
        let count = QuickFolderSorter.countNewer(raw, than: since)
        badgeView.stringValue = count > 99 ? "99+" : " \(count) "
        badgeView.isHidden = count == 0
        toolTip = count > 0 ? "\(folder.name) – \(count) new" : folder.name
    }

    /// Clears the badge: remembers now as the last time the folder was opened.
    private func markOpened() {
        guard folder.showBadge,
              let index = settings.quickFolders.firstIndex(where: { $0.id == folder.id }) else {
            return
        }
        settings.quickFolders[index].lastOpened = Date()
    }

    // MARK: Mouse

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
        let menuContext = FolderContentsMenu.Context(
            title: folder.name,
            folderURL: folder.url,
            sortOrder: folder.sortOrder,
            foldersFirst: folder.foldersFirst
        )
        switch folder.display {
        case .folder:
            NSWorkspace.shared.open(folder.url)
        case .list:
            FolderContentsMenu.shared.showList(items(), context: menuContext, from: self)
        case .stack:
            FolderContentsMenu.shared.showStack(items(), context: menuContext, from: self)
        }
        // After the menu closes: the badge restarts from now.
        markOpened()
    }

    /// Middle click: open the folder (or a smart folder's search location) in Finder.
    override func otherMouseDown(with event: NSEvent) {
        guard event.buttonNumber == 2 else {
            super.otherMouseDown(with: event)
            return
        }
        isHovered = false
        NSWorkspace.shared.open(folder.url)
        markOpened()
    }

    override func rightMouseDown(with event: NSEvent) {
        isHovered = false
        let menu = NSMenu()
        menu.autoenablesItems = false

        let header = NSMenuItem(title: folder.kind == .smart ? "\(folder.name) (Smart Folder)" : folder.name, action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        menu.addItem(submenu("Show as", QuickFolderDisplay.allCases.map { ($0.title, $0.rawValue, $0 == folder.display) }, #selector(changeDisplay(_:))))
        let sortMenu = submenu("Sort by", QuickFolderSort.allCases.map { ($0.title, $0.rawValue, $0 == folder.sortOrder) }, #selector(changeSort(_:)))
        sortMenu.submenu?.addItem(.separator())
        let foldersFirst = NSMenuItem(title: "Folders First", action: #selector(toggleFoldersFirst(_:)), keyEquivalent: "")
        foldersFirst.target = self
        foldersFirst.state = folder.foldersFirst ? .on : .off
        sortMenu.submenu?.addItem(foldersFirst)
        menu.addItem(sortMenu)

        let badge = NSMenuItem(title: "Show Badge for New Items", action: #selector(toggleBadge(_:)), keyEquivalent: "")
        badge.target = self
        badge.state = folder.showBadge ? .on : .off
        menu.addItem(badge)

        menu.addItem(.separator())
        let open = NSMenuItem(title: folder.kind == .smart ? "Open Search Location in Finder" : "Open in Finder", action: #selector(openInFinder(_:)), keyEquivalent: "")
        open.target = self
        menu.addItem(open)
        let edit = NSMenuItem(title: "Edit in Settings…", action: #selector(openSettings(_:)), keyEquivalent: "")
        edit.target = self
        menu.addItem(edit)
        let remove = NSMenuItem(title: "Remove from Launcher", action: #selector(removeFolder(_:)), keyEquivalent: "")
        remove.target = self
        menu.addItem(remove)

        _ = menu.popUp(positioning: nil, at: NSPoint(x: 0, y: bounds.height + 4), in: self)
    }

    private func submenu(_ title: String, _ entries: [(String, String, Bool)], _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        for entry in entries {
            let child = NSMenuItem(title: entry.0, action: action, keyEquivalent: "")
            child.target = self
            child.representedObject = entry.1
            child.state = entry.2 ? .on : .off
            submenu.addItem(child)
        }
        item.submenu = submenu
        return item
    }

    private func update(_ change: (inout QuickFolder) -> Void) {
        guard let index = settings.quickFolders.firstIndex(where: { $0.id == folder.id }) else {
            return
        }
        var copy = settings.quickFolders[index]
        change(&copy)
        settings.quickFolders[index] = copy
    }

    @objc
    private func changeDisplay(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let display = QuickFolderDisplay(rawValue: raw) else {
            return
        }
        update { $0.display = display }
    }

    @objc
    private func changeSort(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let order = QuickFolderSort(rawValue: raw) else {
            return
        }
        update { $0.sortOrder = order }
    }

    @objc
    private func toggleFoldersFirst(_ sender: Any?) {
        update { $0.foldersFirst.toggle() }
    }

    @objc
    private func toggleBadge(_ sender: Any?) {
        update { folder in
            folder.showBadge.toggle()
            if folder.showBadge {
                folder.lastOpened = Date()
            }
        }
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

    private func updateBackground() {
        let fill: NSColor
        if isDropTarget {
            fill = NSColor.controlAccentColor.withAlphaComponent(0.35)
        } else if isHovered {
            fill = TaskbarTheme.subtleFill(0.1)
        } else {
            fill = .clear
        }
        layer?.backgroundColor = resolvedCGColor(fill)
    }

    // MARK: Drag and drop (plain folders)

    private func droppedFileURLs(_ info: NSDraggingInfo) -> [URL] {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        return info.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL] ?? []
    }

    private func dragOperation(for info: NSDraggingInfo) -> NSDragOperation {
        let urls = droppedFileURLs(info)
        guard !urls.isEmpty else {
            return []
        }
        // Dropping the folder onto itself or a file already in it does nothing.
        if urls.allSatisfy({ $0.deletingLastPathComponent().standardizedFileURL == folder.url.standardizedFileURL || $0.standardizedFileURL == folder.url.standardizedFileURL }) {
            return []
        }
        if NSEvent.modifierFlags.contains(.option) || !urls.allSatisfy({ sameVolume($0, folder.url) }) {
            return .copy
        }
        return .move
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        let operation = dragOperation(for: sender)
        isDropTarget = operation != []
        return operation
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        dragOperation(for: sender)
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        isDropTarget = false
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        isDropTarget = false
        let operation = dragOperation(for: sender)
        let urls = droppedFileURLs(sender)
        guard operation != [], !urls.isEmpty else {
            return false
        }
        let destinationFolder = folder.url
        let copying = operation == .copy
        DispatchQueue.global(qos: .userInitiated).async {
            var failures: [String] = []
            for source in urls {
                let target = Self.uniqueDestination(for: source.lastPathComponent, in: destinationFolder)
                do {
                    if copying {
                        try FileManager.default.copyItem(at: source, to: target)
                    } else {
                        try FileManager.default.moveItem(at: source, to: target)
                    }
                } catch {
                    failures.append(source.lastPathComponent)
                }
            }
            guard !failures.isEmpty else {
                return
            }
            DispatchQueue.main.async {
                let alert = NSAlert()
                alert.messageText = copying ? "Some items could not be copied" : "Some items could not be moved"
                alert.informativeText = failures.joined(separator: ", ")
                alert.runModal()
            }
        }
        return true
    }

    private func sameVolume(_ lhs: URL, _ rhs: URL) -> Bool {
        let left = try? lhs.resourceValues(forKeys: [.volumeIdentifierKey]).volumeIdentifier as? NSObject
        let right = try? rhs.resourceValues(forKeys: [.volumeIdentifierKey]).volumeIdentifier as? NSObject
        guard let l = left, let r = right else {
            return false
        }
        return l.isEqual(r)
    }

    /// "Report.pdf" -> "Report 2.pdf" if the name is taken, like Finder.
    private static func uniqueDestination(for name: String, in folder: URL) -> URL {
        var candidate = folder.appendingPathComponent(name)
        guard FileManager.default.fileExists(atPath: candidate.path) else {
            return candidate
        }
        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        var number = 2
        repeat {
            let numbered = ext.isEmpty ? "\(base) \(number)" : "\(base) \(number).\(ext)"
            candidate = folder.appendingPathComponent(numbered)
            number += 1
        } while FileManager.default.fileExists(atPath: candidate.path)
        return candidate
    }
}

/// WinDock: menus that show a folder's contents, as a list (with submenus for subfolders,
/// filled when opened) or as a stack (a grid of large icons). Shared by all Quick Folders.
final class FolderContentsMenu: NSObject, NSMenuDelegate {
    static let shared = FolderContentsMenu()

    struct Context {
        let title: String
        /// The folder (or a smart folder's search location), for "Open in Finder".
        let folderURL: URL
        let sortOrder: QuickFolderSort
        let foldersFirst: Bool
    }

    private static let maxListItems = 80
    private static let maxStackItems = 25
    private static let stackColumns = 5
    private static let stackCell = NSSize(width: 86, height: 84)

    private var submenuFolders: [ObjectIdentifier: URL] = [:]
    private var currentSort: QuickFolderSort = .name
    private var currentFoldersFirst = true
    private var stackURLs: [URL] = []
    private weak var activeStackMenu: NSMenu?

    // MARK: Folder contents

    /// Visible items of a folder, unsorted.
    static func listing(of url: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: QuickFolderSorter.resourceKeys,
            options: [.skipsHiddenFiles]
        )) ?? []
    }

    /// A real folder (not an app or other package).
    static func isFolder(_ url: URL) -> Bool {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
        return values?.isDirectory == true && values?.isPackage != true
    }

    // MARK: List

    func showList(_ items: [URL], context: Context, from view: NSView) {
        submenuFolders.removeAll()
        currentSort = context.sortOrder
        currentFoldersFirst = context.foldersFirst
        let menu = NSMenu(title: context.title)
        menu.autoenablesItems = false
        menu.addItem(Self.header(context.title))
        add(items, to: menu, folderURL: context.folderURL)
        menu.addItem(.separator())
        menu.addItem(openInFinderItem(context.folderURL))
        _ = menu.popUp(positioning: nil, at: NSPoint(x: 0, y: view.bounds.height + 4), in: view)
    }

    private func add(_ items: [URL], to menu: NSMenu, folderURL: URL) {
        if items.isEmpty {
            let empty = NSMenuItem(title: "Empty", action: nil, keyEquivalent: "")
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
            more.representedObject = folderURL
            menu.addItem(more)
        }
    }

    /// Fills a subfolder's submenu the first time it opens.
    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu.items.isEmpty, let url = submenuFolders[ObjectIdentifier(menu)] else {
            return
        }
        let items = QuickFolderSorter.sort(Self.listing(of: url), by: currentSort, foldersFirst: currentFoldersFirst)
        add(items, to: menu, folderURL: url)
        menu.addItem(.separator())
        menu.addItem(openInFinderItem(url))
    }

    // MARK: Stack

    func showStack(_ all: [URL], context: Context, from view: NSView) {
        let items = Array(all.prefix(Self.maxStackItems))
        let menu = NSMenu(title: context.title)
        menu.autoenablesItems = false
        menu.addItem(Self.header(context.title))

        if items.isEmpty {
            let empty = NSMenuItem(title: "Empty", action: nil, keyEquivalent: "")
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
                more.representedObject = context.folderURL
                menu.addItem(more)
            }
        }

        menu.addItem(.separator())
        menu.addItem(openInFinderItem(context.folderURL))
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
