import AppKit

struct WindowSwitcherItem: Equatable {
    let id: String
    let cgWindowID: CGWindowID?
    let appName: String
    let title: String
    let icon: NSImage?
}

/// Captures switcher thumbnails one at a time, highest priority first.
/// Main-queue only. WinDock / Catalina: completion-handler version of the
/// upstream async worker; `generation` invalidates work after `cancel()`.
final class WindowSwitcherThumbnailProvider {
    typealias Completion = (NSImage?) -> Void

    private let thumbnailService: ThumbnailService
    private let thumbnailSize: CGSize
    private var isWorking = false
    private var generation = 0
    private var pendingWindowIDs: [CGWindowID] = []
    private var pendingWindowIDSet = Set<CGWindowID>()
    private var inFlightWindowIDs = Set<CGWindowID>()
    private var completionsByWindowID: [CGWindowID: [Completion]] = [:]

    init(
        thumbnailService: ThumbnailService,
        thumbnailSize: CGSize = CGSize(width: 360, height: 230)
    ) {
        self.thumbnailService = thumbnailService
        self.thumbnailSize = thumbnailSize
    }

    func cachedThumbnail(for windowID: CGWindowID) -> NSImage? {
        thumbnailService.cachedThumbnail(windowID: windowID)
    }

    func requestThumbnail(
        windowID: CGWindowID,
        completion: @escaping Completion
    ) {
        guard windowID != 0 else {
            completion(nil)
            return
        }

        if let cachedThumbnail = cachedThumbnail(for: windowID) {
            completion(cachedThumbnail)
            return
        }

        completionsByWindowID[windowID, default: []].append(completion)

        if !pendingWindowIDSet.contains(windowID), !inFlightWindowIDs.contains(windowID) {
            pendingWindowIDs.append(windowID)
            pendingWindowIDSet.insert(windowID)
        }

        startWorkerIfNeeded()
    }

    func prioritize(windowID: CGWindowID) {
        guard let index = pendingWindowIDs.firstIndex(of: windowID), index > 0 else {
            return
        }

        pendingWindowIDs.remove(at: index)
        pendingWindowIDs.insert(windowID, at: 0)
    }

    func cancel() {
        generation += 1
        isWorking = false
        pendingWindowIDs.removeAll()
        pendingWindowIDSet.removeAll()
        inFlightWindowIDs.removeAll()
        completionsByWindowID.removeAll()
    }

    private func startWorkerIfNeeded() {
        guard !isWorking else {
            return
        }

        isWorking = true
        processNext(generation: generation)
    }

    private func processNext(generation workerGeneration: Int) {
        guard workerGeneration == generation else {
            return
        }

        guard !pendingWindowIDs.isEmpty else {
            isWorking = false
            return
        }

        let windowID = pendingWindowIDs.removeFirst()
        pendingWindowIDSet.remove(windowID)
        inFlightWindowIDs.insert(windowID)

        thumbnailService.captureThumbnail(windowID: windowID, size: thumbnailSize) { [weak self] image in
            guard let self = self, workerGeneration == self.generation else {
                return
            }

            self.inFlightWindowIDs.remove(windowID)
            let completions = self.completionsByWindowID.removeValue(forKey: windowID) ?? []
            completions.forEach { $0(image) }
            self.processNext(generation: workerGeneration)
        }
    }
}

final class WindowSwitcherPanel: NSPanel {
    private let switcherView = WindowSwitcherOverlayView()

    init(screen: NSScreen) {
        super.init(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isFloatingPanel = true
        ignoresMouseEvents = true
        level = .screenSaver
        collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]
        contentView = switcherView
    }

    func update(
        screen: NSScreen,
        items: [WindowSwitcherItem],
        selectedIndex: Int,
        style: TaskbarThemeStyle,
        thumbnailProvider: WindowSwitcherThumbnailProvider
    ) {
        setFrame(screen.frame, display: true)
        switcherView.update(
            items: items,
            selectedIndex: selectedIndex,
            style: style,
            thumbnailProvider: thumbnailProvider
        )
    }

    func closeSwitcher() {
        orderOut(nil)
        switcherView.clear()
    }
}

/// WinDock: a box in the current taskbar theme, centered on the screen, holding the windows
/// in a grid (as many rows as needed, smaller cards when there are very many).
private final class WindowSwitcherOverlayView: NSView {
    private static let cardSize = CGSize(width: 228, height: 176)
    private static let cardSpacing: CGFloat = 10
    private static let boxPadding: CGFloat = 16
    private static let boxRadius: CGFloat = 14

    private let shadowView = NSView()
    private let boxView = TaskbarThemeBackgroundView()
    private let cardContainer = WindowSwitcherGridView()
    private var cardViews: [WindowSwitcherCardView] = []
    private var generation = UUID()
    private var selectedIndex = 0
    private var currentItemIDs: [String] = []
    private var style = TaskbarThemeStyle.macOSGray

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        shadowView.wantsLayer = true
        addSubview(shadowView)
        addSubview(boxView)
        addSubview(cardContainer)
    }

    required init?(coder: NSCoder) {
        nil
    }

    func update(
        items: [WindowSwitcherItem],
        selectedIndex: Int,
        style: TaskbarThemeStyle,
        thumbnailProvider: WindowSwitcherThumbnailProvider
    ) {
        let nextItemIDs = items.map { $0.id }
        self.selectedIndex = min(max(0, selectedIndex), max(0, items.count - 1))

        if nextItemIDs == currentItemIDs && style == self.style {
            updateCardSelection()
            if items.indices.contains(self.selectedIndex), let windowID = items[self.selectedIndex].cgWindowID {
                thumbnailProvider.prioritize(windowID: windowID)
            }
            return
        }

        generation = UUID()
        currentItemIDs = nextItemIDs
        self.style = style
        applyTheme()

        cardViews.forEach { $0.removeFromSuperview() }
        cardViews = items.map { item in
            let cardView = WindowSwitcherCardView(item: item, style: style)
            cardContainer.addSubview(cardView)
            return cardView
        }
        updateCardSelection()
        loadThumbnails(for: items, thumbnailProvider: thumbnailProvider)
        needsLayout = true
        layoutSubtreeIfNeeded()
    }

    func clear() {
        generation = UUID()
        currentItemIDs.removeAll()
    }

    private func loadThumbnails(for items: [WindowSwitcherItem], thumbnailProvider: WindowSwitcherThumbnailProvider) {
        // The selected window first, then the ones closest to it.
        let order = items.indices.sorted { abs($0 - selectedIndex) < abs($1 - selectedIndex) }
        let generation = self.generation
        for index in order {
            guard let windowID = items[index].cgWindowID else {
                continue
            }
            thumbnailProvider.requestThumbnail(windowID: windowID) { [weak self] image in
                guard let self = self,
                      self.generation == generation,
                      self.cardViews.indices.contains(index) else {
                    return
                }
                self.cardViews[index].thumbnail = image
            }
        }
    }

    private func updateCardSelection() {
        for (index, cardView) in cardViews.enumerated() {
            cardView.isSelected = index == selectedIndex
        }
    }

    private var isDark: Bool {
        let appearance = TaskbarTheme.appearance(for: style) ?? NSApp.effectiveAppearance
        return appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }

    private func applyTheme() {
        appearance = TaskbarTheme.appearance(for: style)
        var fill = TaskbarTheme.roundedFill(for: style, isDark: isDark)
        if NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency, let colors = fill {
            fill = (colors.top.withAlphaComponent(1), colors.bottom.withAlphaComponent(1))
        }
        boxView.apply(fill, ribs: TaskbarTheme.ribs(for: style))
        boxView.layer?.cornerRadius = Self.boxRadius
        boxView.layer?.masksToBounds = true
        boxView.layer?.borderWidth = TaskbarTheme.outlineWidth
        boxView.layer?.borderColor = boxView.resolvedCGColor(TaskbarTheme.outlineColor(for: style))
    }

    override func layout() {
        super.layout()
        let count = cardViews.count
        guard count > 0, bounds.width > 0 else {
            return
        }

        // Shrink the cards until all rows fit on the screen.
        let maxWidth = bounds.width * 0.86
        let maxHeight = bounds.height * 0.80
        var scale: CGFloat = 1
        var columns = 1
        var rows = 1
        var card = Self.cardSize
        while true {
            card = CGSize(width: floor(Self.cardSize.width * scale), height: floor(Self.cardSize.height * scale))
            let fitting = Int((maxWidth - Self.boxPadding * 2 + Self.cardSpacing) / (card.width + Self.cardSpacing))
            columns = max(1, min(count, fitting))
            rows = (count + columns - 1) / columns
            let height = CGFloat(rows) * (card.height + Self.cardSpacing) - Self.cardSpacing + Self.boxPadding * 2
            if height <= maxHeight || scale <= 0.45 {
                break
            }
            scale -= 0.05
        }

        let gridWidth = CGFloat(columns) * (card.width + Self.cardSpacing) - Self.cardSpacing
        let gridHeight = CGFloat(rows) * (card.height + Self.cardSpacing) - Self.cardSpacing
        let size = CGSize(width: gridWidth + Self.boxPadding * 2, height: gridHeight + Self.boxPadding * 2)
        let box = NSRect(
            x: floor(bounds.midX - size.width / 2),
            y: floor(bounds.midY - size.height / 2),
            width: size.width,
            height: size.height
        )
        boxView.frame = box
        shadowView.frame = box
        shadowView.layer?.shadowColor = NSColor.black.cgColor
        shadowView.layer?.shadowOpacity = 0.40
        shadowView.layer?.shadowRadius = 22
        shadowView.layer?.shadowOffset = CGSize(width: 0, height: -10)
        shadowView.layer?.shadowPath = CGPath(
            roundedRect: CGRect(origin: .zero, size: size),
            cornerWidth: Self.boxRadius,
            cornerHeight: Self.boxRadius,
            transform: nil
        )
        cardContainer.frame = box.insetBy(dx: Self.boxPadding, dy: Self.boxPadding)

        for (index, cardView) in cardViews.enumerated() {
            let row = index / columns
            let inRow = row == rows - 1 ? count - row * columns : columns
            // A last row that is not full is centered.
            let indent = floor(CGFloat(columns - inRow) * (card.width + Self.cardSpacing) / 2)
            cardView.frame = NSRect(
                x: indent + CGFloat(index % columns) * (card.width + Self.cardSpacing),
                y: CGFloat(row) * (card.height + Self.cardSpacing),
                width: card.width,
                height: card.height
            )
            cardView.needsLayout = true
        }
    }
}

/// Top-down coordinates, so the first row of cards is at the top.
private final class WindowSwitcherGridView: NSView {
    override var isFlipped: Bool {
        true
    }
}

/// One window: icon and title on top, the window picture below. Colours, corners and the
/// selected look come from the taskbar theme, like the window buttons.
private final class WindowSwitcherCardView: NSView {
    private static let headerHeight: CGFloat = 32
    private static let inset: CGFloat = 8

    private let style: TaskbarThemeStyle
    private let iconView = NSImageView()
    private let titleField = NSTextField(labelWithString: "")
    private let thumbnailView = NSImageView()
    private let fallbackIconView = NSImageView()

    var isSelected = false {
        didSet { applyStyle() }
    }

    var thumbnail: NSImage? {
        get { thumbnailView.image }
        set {
            thumbnailView.image = newValue
            fallbackIconView.isHidden = newValue != nil
        }
    }

    init(item: WindowSwitcherItem, style: TaskbarThemeStyle) {
        self.style = style
        super.init(frame: .zero)
        wantsLayer = true

        iconView.image = item.icon
        iconView.imageScaling = .scaleProportionallyUpOrDown
        addSubview(iconView)

        let title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
        titleField.stringValue = title.isEmpty ? item.appName : title
        titleField.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        titleField.lineBreakMode = .byTruncatingTail
        addSubview(titleField)

        thumbnailView.imageScaling = .scaleProportionallyUpOrDown
        addSubview(thumbnailView)

        fallbackIconView.image = item.icon
        fallbackIconView.imageScaling = .scaleProportionallyUpOrDown
        addSubview(fallbackIconView)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override var isFlipped: Bool {
        true
    }

    override func layout() {
        super.layout()
        let inset = Self.inset
        iconView.frame = NSRect(x: inset, y: (Self.headerHeight - 18) / 2 + 1, width: 18, height: 18)
        titleField.frame = NSRect(
            x: inset + 24,
            y: (Self.headerHeight - 16) / 2 + 1,
            width: max(1, bounds.width - inset * 2 - 24),
            height: 16
        )
        let picture = NSRect(
            x: inset,
            y: Self.headerHeight,
            width: max(1, bounds.width - inset * 2),
            height: max(1, bounds.height - Self.headerHeight - inset)
        )
        thumbnailView.frame = picture
        let side = min(56, picture.height * 0.6)
        fallbackIconView.frame = NSRect(x: picture.midX - side / 2, y: picture.midY - side / 2, width: side, height: side)
        applyStyle()
    }

    private func applyStyle() {
        let colors = TaskbarTheme.buttonColors(
            for: style,
            isActive: isSelected,
            isHovered: false,
            needsAttention: false,
            height: bounds.height
        )
        let fill = colors?.fill ?? (isSelected ? NSColor.controlAccentColor.withAlphaComponent(0.25) : TaskbarTheme.subtleFill(0.05))
        var border = colors?.border ?? TaskbarTheme.subtleFill(0.10)
        // Some themes have a very soft active border; the selection must be easy to see.
        if isSelected && (colors == nil || style == .macOSGray || style == .darkGlass) {
            border = .controlAccentColor
        }
        layer?.cornerRadius = TaskbarTheme.buttonCornerRadius(for: style) ?? 6
        layer?.backgroundColor = resolvedCGColor(fill)
        layer?.borderColor = resolvedCGColor(border)
        layer?.borderWidth = isSelected ? 2.5 : 1
        titleField.textColor = TaskbarTheme.titleColor(for: style, isActive: isSelected, isDimmed: false) ?? .labelColor
    }
}
