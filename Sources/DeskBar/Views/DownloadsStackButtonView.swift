import AppKit

/// WinDock: "Downloads" in the launcher zone, like the Downloads stack in the Dock.
/// Shown when Settings > Launcher > "Show Downloads" is on. A click opens a menu with
/// the most recently added files (newest first); choosing one opens it. The last items
/// open the Downloads folder in Finder.
final class DownloadsStackButtonView: NSView {
    static let buttonWidth: CGFloat = 32

    private let iconView = NSImageView()
    private var trackingAreaRef: NSTrackingArea?
    private var isHovered = false {
        didSet {
            updateBackground()
        }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 6
        toolTip = "Downloads"

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.imageScaling = .scaleProportionallyUpOrDown
        if let url = DownloadsMenu.downloadsURL {
            iconView.image = NSWorkspace.shared.icon(forFile: url.path)
        }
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
        showMenu()
    }

    override func rightMouseDown(with event: NSEvent) {
        showMenu()
    }

    private func showMenu() {
        isHovered = false
        DownloadsMenu.shared.show(from: self, atX: 0)
    }

    private func updateBackground() {
        layer?.backgroundColor = resolvedCGColor(isHovered ? TaskbarTheme.subtleFill(0.1) : NSColor.clear)
    }
}

/// WinDock: the Downloads menu, shared by the Downloads button and the "Show Downloads"
/// mouse shortcut (Settings > Shortcuts).
final class DownloadsMenu: NSObject {
    static let shared = DownloadsMenu()
    private static let maximumItems = 20

    static var downloadsURL: URL? {
        FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
    }

    /// Pops the menu up just above `view`, at `x` (view coordinates).
    func show(from view: NSView, atX x: CGFloat) {
        _ = makeMenu().popUp(positioning: nil, at: NSPoint(x: x, y: view.bounds.height + 4), in: view)
    }

    /// Pops the menu up above `view`, at the mouse pointer's horizontal position.
    func showAtMouse(from view: NSView) {
        var x: CGFloat = 0
        if let window = view.window {
            let windowPoint = window.convertPoint(fromScreen: NSEvent.mouseLocation)
            x = view.convert(windowPoint, from: nil).x
        }
        show(from: view, atX: x)
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        let header = NSMenuItem(title: "Downloads", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        let files = Self.recentFiles()
        if files.isEmpty {
            let empty = NSMenuItem(title: "No files", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            empty.indentationLevel = 1
            menu.addItem(empty)
        }

        for url in files {
            let item = NSMenuItem(title: url.lastPathComponent, action: #selector(openFile(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = url
            let icon = NSWorkspace.shared.icon(forFile: url.path)
            icon.size = NSSize(width: 24, height: 24)
            item.image = icon
            item.toolTip = url.path
            menu.addItem(item)

            // Hold Option to reveal the file in Finder instead of opening it.
            let reveal = NSMenuItem(title: "Show “\(url.lastPathComponent)” in Finder", action: #selector(revealFile(_:)), keyEquivalent: "")
            reveal.target = self
            reveal.representedObject = url
            reveal.image = icon
            reveal.isAlternate = true
            reveal.keyEquivalentModifierMask = [.option]
            menu.addItem(reveal)
        }

        menu.addItem(.separator())
        let openFolder = NSMenuItem(title: "Open in Finder", action: #selector(openDownloadsFolder(_:)), keyEquivalent: "")
        openFolder.target = self
        menu.addItem(openFolder)
        return menu
    }

    /// Newest first, by the date the file was added to Downloads (falls back to the
    /// modification date). Hidden files are skipped.
    private static func recentFiles() -> [URL] {
        guard let folder = downloadsURL else {
            return []
        }
        let keys: [URLResourceKey] = [.addedToDirectoryDateKey, .contentModificationDateKey]
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        let dated = urls.map { url -> (url: URL, date: Date) in
            let values = try? url.resourceValues(forKeys: Set(keys))
            let date = values?.addedToDirectoryDate ?? values?.contentModificationDate ?? .distantPast
            return (url, date)
        }
        let sorted = dated.sorted { $0.date > $1.date }
        return Array(sorted.prefix(maximumItems)).map { $0.url }
    }

    @objc
    private func openFile(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    @objc
    private func revealFile(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else {
            return
        }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    @objc
    private func openDownloadsFolder(_ sender: Any?) {
        guard let url = Self.downloadsURL else {
            return
        }
        NSWorkspace.shared.open(url)
    }
}
