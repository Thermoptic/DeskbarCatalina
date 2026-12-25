import AppKit

/// WinDock: the box above the Screen Capture widget with the latest captures.
/// Click a picture to copy it to the clipboard, Option-click copies its path, drag it into
/// any app to drop the file there, right-click for more.

enum CaptureTileAction: Int {
    case copyImage = 0
    case copyFile
    case copyPath
    case open
    case reveal
    case trash
}

// MARK: - Controller

final class CaptureRecentsController: NSObject, NSPopoverDelegate {
    static let shared = CaptureRecentsController()
    static let visibilityChanged = Notification.Name("DeskBarCaptureRecentsVisibilityChanged")

    private let popover = NSPopover()
    private weak var anchorView: NSView?
    private let service = ScreenCaptureService.shared
    private let settings = ScreenCaptureSettings.shared

    private override init() {
        super.init()
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
    }

    func isShown(for view: NSView) -> Bool {
        popover.isShown && anchorView === view
    }

    func toggle(relativeTo view: NSView) {
        if popover.isShown {
            let sameAnchor = anchorView === view
            popover.performClose(nil)
            if sameAnchor {
                return
            }
        }
        service.recentItems { [weak self] items in
            self?.present(items: items, relativeTo: view)
        }
    }

    func close() {
        if popover.isShown {
            popover.performClose(nil)
        }
    }

    private func present(items: [CaptureItem], relativeTo view: NSView) {
        guard view.window != nil else {
            return
        }
        anchorView = view
        install(items: items)
        popover.show(relativeTo: view.bounds, of: view, preferredEdge: .maxY)
        NotificationCenter.default.post(name: Self.visibilityChanged, object: nil)
    }

    private func install(items: [CaptureItem]) {
        let content = makeContent(items: items)
        let viewController = NSViewController()
        viewController.view = content
        popover.contentViewController = viewController
        popover.contentSize = content.frame.size
    }

    private func reload() {
        service.recentItems { [weak self] items in
            guard let self = self, self.popover.isShown else {
                return
            }
            self.install(items: items)
        }
    }

    func popoverDidClose(_ notification: Notification) {
        anchorView = nil
        NotificationCenter.default.post(name: Self.visibilityChanged, object: nil)
    }

    // MARK: Content

    private func makeContent(items: [CaptureItem]) -> NSView {
        let columns = items.count > 9 ? 4 : 3
        let title = NSTextField(labelWithString: "Recent captures")
        title.font = NSFont.boldSystemFont(ofSize: 12)

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let folderButton = NSButton(title: "Open folder", target: self, action: #selector(openFolder(_:)))
        folderButton.bezelStyle = .inline
        folderButton.controlSize = .small
        folderButton.font = NSFont.systemFont(ofSize: 11)

        let header = NSStackView(views: [title, spacer, folderButton])
        header.orientation = .horizontal
        header.alignment = .centerY
        header.distribution = .fill
        header.spacing = 8

        var rows: [NSView] = [header]
        if items.isEmpty {
            let empty = NSTextField(wrappingLabelWithString: "Nothing captured yet. Use the buttons next to this one, or the macOS shortcut Shift-Command-4. New pictures show up here.")
            empty.textColor = .secondaryLabelColor
            empty.font = NSFont.systemFont(ofSize: 11)
            empty.preferredMaxLayoutWidth = 260
            rows.append(empty)
        } else {
            var index = 0
            while index < items.count {
                let slice = Array(items[index..<min(index + columns, items.count)])
                let tiles = slice.map { makeTile(for: $0) }
                let row = NSStackView(views: tiles)
                row.orientation = .horizontal
                row.alignment = .top
                row.spacing = 8
                rows.append(row)
                index += columns
            }
        }

        let stack = NSStackView(views: rows)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        if let firstRow = rows.first {
            firstRow.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }

        let root = NSView()
        root.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: root.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -12)
        ])
        root.translatesAutoresizingMaskIntoConstraints = false
        let size = root.fittingSize
        root.translatesAutoresizingMaskIntoConstraints = true
        root.frame = NSRect(origin: .zero, size: size)
        return root
    }

    private func makeTile(for item: CaptureItem) -> CaptureTileView {
        let tile = CaptureTileView(item: item)
        tile.onClick = { [weak self, weak tile] modifiers in
            guard let tile = tile else {
                return
            }
            self?.activate(item, modifiers: modifiers, tile: tile)
        }
        tile.onAction = { [weak self] action in
            self?.perform(action, on: item)
        }
        tile.onDragFinished = { [weak self] in
            self?.close()
        }
        return tile
    }

    // MARK: Actions

    private func activate(_ item: CaptureItem, modifiers: NSEvent.ModifierFlags, tile: CaptureTileView) {
        let wantsPath = modifiers.contains(.option)
        let message: String
        if wantsPath {
            service.copyPath(item.url)
            message = "Copied the file path"
        } else {
            service.copyToPasteboard(item.url, isVideo: item.isVideo)
            message = item.isVideo ? "Copied the video file" : "Copied the image"
        }
        finishCopy(message: message, item: item, tile: tile)
    }

    private func finishCopy(message: String, item: CaptureItem, tile: CaptureTileView?) {
        let anchor = anchorView
        if settings.recentsCloseAfterCopy {
            close()
        } else {
            tile?.flashCopied()
        }
        if settings.showToast, let anchor = anchor {
            service.thumbnail(for: item, size: 96) { image in
                CaptureToast.shared.show(image: image, text: message, anchor: anchor)
            }
        }
    }

    private func perform(_ action: CaptureTileAction, on item: CaptureItem) {
        switch action {
        case .copyImage:
            service.copyToPasteboard(item.url, isVideo: item.isVideo)
            finishCopy(message: item.isVideo ? "Copied the video file" : "Copied the image", item: item, tile: nil)
        case .copyFile:
            service.copyFile(item.url)
            finishCopy(message: "Copied the file", item: item, tile: nil)
        case .copyPath:
            service.copyPath(item.url)
            finishCopy(message: "Copied the file path", item: item, tile: nil)
        case .open:
            close()
            NSWorkspace.shared.open(item.url)
        case .reveal:
            close()
            NSWorkspace.shared.activateFileViewerSelecting([item.url])
        case .trash:
            service.trash(item) { [weak self] in
                self?.reload()
            }
        }
    }

    @objc
    private func openFolder(_ sender: Any?) {
        close()
        service.revealFolder()
    }
}

// MARK: - Tile

final class CaptureTileView: NSView, NSDraggingSource {
    static let tileSize = NSSize(width: 140, height: 96)

    let item: CaptureItem
    var onClick: ((NSEvent.ModifierFlags) -> Void)?
    var onAction: ((CaptureTileAction) -> Void)?
    var onDragFinished: (() -> Void)?

    private let imageView = NSImageView()
    private let caption = NSTextField(labelWithString: "")
    private let flashLabel = NSTextField(labelWithString: " Copied ")
    private var mouseDownPoint: NSPoint?
    private var didDrag = false
    private var isHovered = false {
        didSet { updateAppearance() }
    }

    init(item: CaptureItem) {
        self.item = item
        super.init(frame: NSRect(origin: .zero, size: Self.tileSize))
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 8
        layer?.borderWidth = 1.5

        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.imageAlignment = .alignCenter
        addSubview(imageView)

        caption.translatesAutoresizingMaskIntoConstraints = false
        caption.font = NSFont.systemFont(ofSize: 10, weight: .medium)
        caption.textColor = .white
        caption.stringValue = " " + (item.isVideo ? "\u{25B6} " : "") + Self.caption(for: item.date) + " "
        caption.wantsLayer = true
        caption.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.55).cgColor
        caption.layer?.cornerRadius = 4
        addSubview(caption)

        flashLabel.translatesAutoresizingMaskIntoConstraints = false
        flashLabel.font = NSFont.systemFont(ofSize: 12, weight: .semibold)
        flashLabel.textColor = .white
        flashLabel.alignment = .center
        flashLabel.wantsLayer = true
        flashLabel.layer?.backgroundColor = NSColor.controlAccentColor.cgColor
        flashLabel.layer?.cornerRadius = 6
        flashLabel.isHidden = true
        addSubview(flashLabel)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: Self.tileSize.width),
            heightAnchor.constraint(equalToConstant: Self.tileSize.height),
            imageView.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            imageView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            imageView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            caption.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            caption.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
            flashLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            flashLabel.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])

        updateAppearance()
        toolTip = item.url.lastPathComponent + "\nClick: copy   Option-click: copy path   Drag: drop the file in another app"
        ScreenCaptureService.shared.thumbnail(for: item, size: Self.tileSize.width) { [weak self] image in
            if let image = image {
                self?.imageView.image = image
            } else if let self = self {
                self.imageView.image = NSWorkspace.shared.icon(forFile: self.item.url.path)
            }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private static func caption(for date: Date) -> String {
        let formatter = DateFormatter()
        if Calendar.current.isDateInToday(date) {
            formatter.dateFormat = "HH:mm"
        } else {
            formatter.dateFormat = "d MMM HH:mm"
        }
        return formatter.string(from: date)
    }

    private func updateAppearance() {
        layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(isHovered ? 0.12 : 0.06).cgColor
        layer?.borderColor = (isHovered ? NSColor.controlAccentColor : NSColor.clear).cgColor
    }

    func flashCopied() {
        flashLabel.isHidden = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
            self?.flashLabel.isHidden = true
        }
    }

    // MARK: Mouse

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        ))
    }

    override func mouseEntered(with event: NSEvent) {
        isHovered = true
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
    }

    override func mouseDown(with event: NSEvent) {
        mouseDownPoint = event.locationInWindow
        didDrag = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard !didDrag, let start = mouseDownPoint else {
            return
        }
        let dx = event.locationInWindow.x - start.x
        let dy = event.locationInWindow.y - start.y
        guard sqrt(dx * dx + dy * dy) > 4 else {
            return
        }
        didDrag = true
        let draggingItem = NSDraggingItem(pasteboardWriter: item.url as NSURL)
        draggingItem.setDraggingFrame(bounds, contents: imageView.image)
        beginDraggingSession(with: [draggingItem], event: event, source: self)
    }

    override func mouseUp(with event: NSEvent) {
        defer {
            mouseDownPoint = nil
            didDrag = false
        }
        guard !didDrag else {
            return
        }
        let point = convert(event.locationInWindow, from: nil)
        guard bounds.contains(point) else {
            return
        }
        onClick?(event.modifierFlags)
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        .copy
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        onDragFinished?()
    }

    // MARK: Menu

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = NSMenu()
        let entries: [(String, CaptureTileAction)] = [
            (item.isVideo ? "Copy Video File" : "Copy Image", .copyImage),
            ("Copy File", .copyFile),
            ("Copy File Path", .copyPath),
            ("Open", .open),
            ("Show in Finder", .reveal),
            ("Move to Trash", .trash)
        ]
        for (index, entry) in entries.enumerated() {
            if index == 3 || index == 5 {
                menu.addItem(.separator())
            }
            let menuItem = NSMenuItem(title: entry.0, action: #selector(menuItemChosen(_:)), keyEquivalent: "")
            menuItem.target = self
            menuItem.tag = entry.1.rawValue
            menu.addItem(menuItem)
        }
        return menu
    }

    @objc
    private func menuItemChosen(_ sender: NSMenuItem) {
        if let action = CaptureTileAction(rawValue: sender.tag) {
            onAction?(action)
        }
    }
}

// MARK: - Toast

/// A small floating note above the widget: "Copied and saved" with a thumbnail.
final class CaptureToast {
    static let shared = CaptureToast()

    private var panel: NSPanel?
    private var hideWorkItem: DispatchWorkItem?

    func show(image: NSImage?, text: String, anchor: NSView, anchorRect fixedRect: NSRect? = nil) {
        guard let anchorWindow = anchor.window else {
            return
        }
        hideWorkItem?.cancel()
        panel?.orderOut(nil)

        var views: [NSView] = []
        if let image = image {
            let imageView = NSImageView()
            imageView.image = image
            imageView.imageScaling = .scaleProportionallyUpOrDown
            imageView.translatesAutoresizingMaskIntoConstraints = false
            imageView.widthAnchor.constraint(equalToConstant: 44).isActive = true
            imageView.heightAnchor.constraint(equalToConstant: 44).isActive = true
            views.append(imageView)
        }
        let label = NSTextField(labelWithString: text)
        label.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        label.textColor = .labelColor
        views.append(label)

        let stack = NSStackView(views: views)
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 8, left: 12, bottom: 8, right: 14)
        stack.translatesAutoresizingMaskIntoConstraints = false

        let effect = NSVisualEffectView()
        effect.material = .hudWindow
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = 10
        effect.layer?.masksToBounds = true
        effect.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: effect.topAnchor),
            stack.bottomAnchor.constraint(equalTo: effect.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: effect.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: effect.trailingAnchor)
        ])
        let size = stack.fittingSize

        let toast = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        toast.contentView = effect
        toast.isOpaque = false
        toast.backgroundColor = .clear
        toast.hasShadow = true
        toast.level = .statusBar
        toast.ignoresMouseEvents = true
        toast.isReleasedWhenClosed = false
        toast.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let anchorRect = fixedRect ?? anchorWindow.convertToScreen(anchor.convert(anchor.bounds, to: nil))
        var origin = NSPoint(x: anchorRect.midX - size.width / 2, y: anchorRect.maxY + 10)
        if let visible = anchorWindow.screen?.visibleFrame {
            origin.x = min(max(origin.x, visible.minX + 8), visible.maxX - size.width - 8)
            origin.y = min(max(origin.y, visible.minY + 8), visible.maxY - size.height - 8)
        }
        toast.setFrame(NSRect(origin: origin, size: size), display: false)
        toast.alphaValue = 0
        toast.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.15
            toast.animator().alphaValue = 1
        }, completionHandler: nil)
        panel = toast

        let work = DispatchWorkItem { [weak self, weak toast] in
            guard let toast = toast else {
                return
            }
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.3
                toast.animator().alphaValue = 0
            }, completionHandler: {
                toast.orderOut(nil)
                if self?.panel === toast {
                    self?.panel = nil
                }
            })
        }
        hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6, execute: work)
    }
}
