import AppKit
import Combine

/// WinDock: the Desktops widget. Collapsed it is one button; expanded it is one button per
/// desktop (Space) showing how many windows are on it, and the arrow to fold it in. Hover a
/// button to see the windows, click it to go there.
final class DesktopSpaceButton: CaptureToolButton {
    var spaceID: UInt64 = 0

    init() {
        super.init(image: NSImage(size: NSSize(width: 1, height: 1)), tooltip: "")
        imagePosition = .noImage
    }

    func setCount(_ count: Int) {
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        attributedTitle = NSAttributedString(string: "\(count)", attributes: [
            .font: NSFont.systemFont(ofSize: 12, weight: .semibold),
            .foregroundColor: Porcelain.isCurrent ? Porcelain.ink : NSColor.labelColor.withAlphaComponent(0.85),
            .paragraphStyle: style
        ])
    }
}

final class SpacesWidgetView: NSView, WidgetTinted, PorcelainTrayContent {
    let tintedWidget = TintedWidgetKind.desktops
    var porcelainTrayViews: [NSView] { stackView.arrangedSubviews.filter { !($0 is TaskbarSeparatorView) } }
    private static let separatorWidth: CGFloat = TaskbarSeparatorView.slotWidth
    private static let stackSpacing: CGFloat = 4
    private static let leadingInset: CGFloat = 4
    private static let widgetHeight: CGFloat = 32

    private let taskbarSettings: TaskbarSettings
    private let displayID: CGDirectDisplayID
    private let settings = SpacesWidgetSettings.shared
    private let stackView = NSStackView()
    private let separatorView = TaskbarSeparatorView()
    private let expandButton = CaptureToolButton(image: SpacesWidgetView.gridImage(), tooltip: "Desktops")
    private let collapseButton = CaptureToolButton(kind: .camera, tooltip: "Fold in")
    private var spaceButtons: [DesktopSpaceButton] = []
    private var snapshot = DesktopSpacesSnapshot()
    private var widthConstraint: NSLayoutConstraint?
    private var cancellables = Set<AnyCancellable>()
    private var timer: Timer?
    private var spaceObserver: NSObjectProtocol?

    var preferredWidthDidChange: (() -> Void)?
    var openSettingsHandler: (() -> Void)?

    init(taskbarSettings: TaskbarSettings, displayID: CGDirectDisplayID) {
        self.taskbarSettings = taskbarSettings
        self.displayID = displayID
        super.init(frame: .zero)

        translatesAutoresizingMaskIntoConstraints = false
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)

        configureSubviews()
        bindState()
        refresh()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        timer?.invalidate()
        if let spaceObserver = spaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(spaceObserver)
        }
    }

    override var intrinsicContentSize: NSSize {
        isHidden ? .zero : NSSize(width: contentWidth(), height: Self.widgetHeight)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func rightMouseDown(with event: NSEvent) {
        NSMenu.popUpContextMenu(makeContextMenu(), with: event, for: self)
    }

    func preferredContentWidth() -> CGFloat {
        isHidden ? 0 : contentWidth()
    }

    // MARK: Setup

    private static func gridImage() -> NSImage {
        let image = NSImage(size: NSSize(width: 16, height: 16), flipped: false) { _ in
            NSColor.black.setStroke()
            for x in [CGFloat(1.5), CGFloat(9)] {
                for y in [CGFloat(2.5), CGFloat(8.5)] {
                    let path = NSBezierPath(roundedRect: NSRect(x: x, y: y, width: 5.5, height: 4.5), xRadius: 1, yRadius: 1)
                    path.lineWidth = 1.3
                    path.stroke()
                }
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    private func configureSubviews() {
        stackView.orientation = .horizontal
        stackView.alignment = .centerY
        stackView.distribution = .fill
        stackView.spacing = Self.stackSpacing
        stackView.edgeInsets = NSEdgeInsets(top: 0, left: Self.leadingInset, bottom: 0, right: 0)
        stackView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stackView)

        collapseButton.makeFoldHandle()
        stackView.addArrangedSubview(separatorView)
        stackView.addArrangedSubview(expandButton)
        stackView.addArrangedSubview(collapseButton)

        let widthConstraint = widthAnchor.constraint(equalToConstant: contentWidth())
        self.widthConstraint = widthConstraint
        NSLayoutConstraint.activate([
            stackView.leadingAnchor.constraint(equalTo: leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: trailingAnchor),
            stackView.topAnchor.constraint(equalTo: topAnchor),
            stackView.bottomAnchor.constraint(equalTo: bottomAnchor),
            widthConstraint,
            heightAnchor.constraint(equalToConstant: Self.widgetHeight)
        ])

        expandButton.target = self
        expandButton.action = #selector(expandWidget(_:))
        collapseButton.target = self
        collapseButton.action = #selector(collapseWidget(_:))
    }

    private func bindState() {
        settings.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    self?.refresh()
                }
            }
            .store(in: &cancellables)

        taskbarSettings.$showZoneSeparators
            .receive(on: RunLoop.main)
            .sink { [weak self] isVisible in
                self?.separatorView.isLineVisible = isVisible
            }
            .store(in: &cancellables)

        spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.update()
        }
    }

    /// macOS does not tell when a desktop is added or removed, so look once a second, but
    /// only while the buttons are visible.
    private func updateTimer() {
        let needed = settings.showWidget && !settings.collapsed
        if needed && timer == nil {
            let newTimer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
                self?.update()
            }
            newTimer.tolerance = 0.2
            RunLoop.main.add(newTimer, forMode: .common)
            timer = newTimer
        } else if !needed {
            timer?.invalidate()
            timer = nil
        }
    }

    // MARK: Content

    /// Reads the desktops again and redraws the buttons if something changed.
    private func update() {
        guard settings.showWidget, !settings.collapsed else {
            return
        }
        let latest = SpacesService.shared.snapshot(displayID: displayID)
        guard latest != snapshot else {
            return
        }
        let countChanged = latest.spaces.count != spaceButtons.count
        snapshot = latest
        applySnapshot()
        if countChanged {
            updateWidth()
        }
    }

    private func applySnapshot() {
        while spaceButtons.count > snapshot.spaces.count {
            let button = spaceButtons.removeLast()
            HoverLabel.shared.cancel(for: button)
            stackView.removeArrangedSubview(button)
            button.removeFromSuperview()
        }
        while spaceButtons.count < snapshot.spaces.count {
            let button = DesktopSpaceButton()
            button.target = self
            button.action = #selector(goToDesktop(_:))
            // Between the expand button and the fold-in arrow.
            stackView.insertArrangedSubview(button, at: 2 + spaceButtons.count)
            spaceButtons.append(button)
        }
        for (index, pair) in zip(spaceButtons, snapshot.spaces).enumerated() {
            let (button, space) = pair
            button.spaceID = space.id
            button.setCount(space.windows.count)
            button.isActiveState = space.id == snapshot.currentID
            button.toolTip = hoverText(number: index + 1, windows: space.windows)
            button.isHidden = settings.collapsed
        }
    }

    private func hoverText(number: Int, windows: [String]) -> String {
        var lines = ["Desktop \(number)"]
        if windows.isEmpty {
            lines.append("No windows")
        } else {
            lines.append(windows.count == 1 ? "1 window:" : "\(windows.count) windows:")
            for window in windows.prefix(12) {
                lines.append(window.count > 60 ? String(window.prefix(59)) + "…" : window)
            }
            if windows.count > 12 {
                lines.append("and \(windows.count - 12) more")
            }
        }
        return lines.joined(separator: "\n")
    }

    // MARK: Layout

    private func refresh() {
        updateTimer()
        if settings.showWidget && !settings.collapsed {
            snapshot = SpacesService.shared.snapshot(displayID: displayID)
            applySnapshot()
        }
        separatorView.isLineVisible = taskbarSettings.showZoneSeparators
        expandButton.isHidden = !settings.collapsed
        collapseButton.isHidden = settings.collapsed
        for button in spaceButtons {
            button.isHidden = settings.collapsed
        }
        isHidden = !settings.showWidget
        updateWidth()
    }

    private func updateWidth() {
        widthConstraint?.constant = contentWidth()
        invalidateIntrinsicContentSize()
        preferredWidthDidChange?()
    }

    private func contentWidth() -> CGFloat {
        guard settings.showWidget else {
            return 0
        }
        var widths: [CGFloat] = showsLeadingSeparator ? [Self.separatorWidth] : []
        if settings.collapsed {
            widths.append(28)
        } else {
            for _ in spaceButtons {
                widths.append(28)
            }
            widths.append(CaptureToolButton.foldWidth)
        }
        let spacing = CGFloat(max(widths.count - 1, 0)) * Self.stackSpacing
        return Self.leadingInset + widths.reduce(0, +) + spacing
    }

    // MARK: Group separator

    var isExpandedLook: Bool {
        !settings.collapsed
    }

    private var showsLeadingSeparator = true

    func setLeadingSeparatorVisible(_ visible: Bool) {
        guard showsLeadingSeparator != visible else {
            return
        }
        showsLeadingSeparator = visible
        separatorView.isHidden = !visible
        widthConstraint?.constant = contentWidth()
        invalidateIntrinsicContentSize()
    }

    // MARK: Actions

    @objc
    private func expandWidget(_ sender: Any?) {
        settings.collapsed = false
    }

    @objc
    private func collapseWidget(_ sender: Any?) {
        settings.collapsed = true
    }

    @objc
    private func goToDesktop(_ sender: Any?) {
        guard let button = sender as? DesktopSpaceButton else {
            return
        }
        HoverLabel.shared.hide()
        let latest = SpacesService.shared.snapshot(displayID: displayID)
        guard let space = latest.spaces.first(where: { $0.id == button.spaceID }) else {
            return
        }
        SpacesService.shared.step(by: space.position - latest.currentPosition)
        if settings.collapseAfterUse {
            settings.collapsed = true
        }
    }

    @objc
    private func openWidgetSettings(_ sender: Any?) {
        openSettingsHandler?()
    }

    @objc
    private func hideWidget(_ sender: Any?) {
        settings.showWidget = false
    }

    // MARK: Menu

    private func makeContextMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        func add(_ title: String, _ action: Selector) {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self
            menu.addItem(item)
        }

        add(settings.collapsed ? "Expand Widget" : "Collapse Widget", settings.collapsed ? #selector(expandWidget(_:)) : #selector(collapseWidget(_:)))
        add("Desktops Widget Settings…", #selector(openWidgetSettings(_:)))
        add("Hide Desktops Widget", #selector(hideWidget(_:)))
        return menu
    }
}
