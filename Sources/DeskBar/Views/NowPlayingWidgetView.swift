import AppKit
import Combine

/// WinDock: the "Now playing" slider widget. Collapsed it is one music-note button (lit while
/// something plays). Expanded it is previous, play/pause and next, plus the artist and title.
/// Works with whatever macOS considers the current player: Music, Spotify, a browser tab.
final class NowPlayingWidgetView: NSView, WidgetTinted, PorcelainTrayContent {
    let tintedWidget = TintedWidgetKind.nowPlaying
    var porcelainTrayViews: [NSView] { stackView.arrangedSubviews.filter { !($0 is TaskbarSeparatorView) } }
    private static let separatorWidth: CGFloat = TaskbarSeparatorView.slotWidth
    private static let buttonSize: CGFloat = 28
    private static let stackSpacing: CGFloat = 4
    private static let leadingInset: CGFloat = 4
    private static let widgetHeight: CGFloat = 32

    private let taskbarSettings: TaskbarSettings
    private let settings = NowPlayingSettings.shared
    private let service = NowPlayingService.shared
    private let stackView = NSStackView()
    private let separatorView = TaskbarSeparatorView()
    private let expandButton = CaptureToolButton(kind: .note, tooltip: "Now playing")
    private let previousButton = CaptureToolButton(kind: .previous, tooltip: "Previous")
    private let playButton = CaptureToolButton(kind: .play, tooltip: "Play")
    private let nextButton = CaptureToolButton(kind: .next, tooltip: "Next")
    private let titleLabel = NSTextField(labelWithString: "")
    private let collapseButton = CaptureToolButton(kind: .note, tooltip: "Fold in")
    private var titleWidthConstraint: NSLayoutConstraint?
    private var widthConstraint: NSLayoutConstraint?
    private var cancellables = Set<AnyCancellable>()

    var preferredWidthDidChange: (() -> Void)?
    var openSettingsHandler: (() -> Void)?

    init(taskbarSettings: TaskbarSettings) {
        self.taskbarSettings = taskbarSettings
        super.init(frame: .zero)

        translatesAutoresizingMaskIntoConstraints = false
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor

        configureSubviews()
        bindState()
        service.start()
        refresh()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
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

    private func configureSubviews() {
        stackView.orientation = .horizontal
        stackView.alignment = .centerY
        stackView.distribution = .fill
        stackView.spacing = Self.stackSpacing
        stackView.edgeInsets = NSEdgeInsets(top: 0, left: Self.leadingInset, bottom: 0, right: 0)
        stackView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stackView)

        collapseButton.makeFoldHandle()

        titleLabel.font = NSFont.systemFont(ofSize: 12)
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.maximumNumberOfLines = 1
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.setContentHuggingPriority(.required, for: .horizontal)
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let titleWidth = titleLabel.widthAnchor.constraint(equalToConstant: CGFloat(settings.textWidth))
        titleWidthConstraint = titleWidth
        titleWidth.isActive = true

        stackView.addArrangedSubview(separatorView)
        stackView.addArrangedSubview(expandButton)
        stackView.addArrangedSubview(previousButton)
        stackView.addArrangedSubview(playButton)
        stackView.addArrangedSubview(nextButton)
        stackView.addArrangedSubview(titleLabel)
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

        let wiring: [(CaptureToolButton, Selector)] = [
            (expandButton, #selector(expandWidget(_:))),
            (collapseButton, #selector(collapseWidget(_:))),
            (previousButton, #selector(previousTrack(_:))),
            (playButton, #selector(togglePlayPause(_:))),
            (nextButton, #selector(nextTrack(_:)))
        ]
        for (button, action) in wiring {
            button.target = self
            button.action = action
        }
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

        service.objectWillChange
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
    }

    // MARK: Group separator

    /// True while the row is unfolded (it then gets its own separator line on the left).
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

    // MARK: Layout

    private func refresh() {
        let collapsedLook = settings.collapsed
        separatorView.isLineVisible = taskbarSettings.showZoneSeparators

        // Collapsed: the note button, lit while music plays; its label names the track.
        expandButton.isHidden = !collapsedLook
        expandButton.isActiveState = service.isPlaying
        expandButton.toolTip = service.hasTrack ? service.summary : "Now playing"

        previousButton.isHidden = collapsedLook || !settings.showSkipButtons
        nextButton.isHidden = collapsedLook || !settings.showSkipButtons
        playButton.isHidden = collapsedLook
        playButton.setIcon(service.isPlaying ? .pause : .play)
        playButton.toolTip = service.isPlaying ? "Pause" : "Play"
        titleLabel.isHidden = collapsedLook || !settings.showTitle
        collapseButton.isHidden = collapsedLook

        if service.hasTrack {
            titleLabel.stringValue = service.summary
            titleLabel.textColor = NSColor.labelColor.withAlphaComponent(0.85)
        } else {
            titleLabel.stringValue = "Nothing playing"
            titleLabel.textColor = .secondaryLabelColor
        }
        titleWidthConstraint?.constant = CGFloat(settings.textWidth)

        let idleAndHidden = settings.hideWhenIdle && !service.hasTrack
        isHidden = !settings.showWidget || idleAndHidden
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
            widths.append(Self.buttonSize)
        } else {
            if settings.showSkipButtons {
                widths.append(Self.buttonSize)
                widths.append(Self.buttonSize)
            }
            widths.append(Self.buttonSize)
            if settings.showTitle {
                widths.append(CGFloat(settings.textWidth))
            }
            widths.append(CaptureToolButton.foldWidth)
        }
        let spacing = CGFloat(max(widths.count - 1, 0)) * Self.stackSpacing
        return Self.leadingInset + widths.reduce(0, +) + spacing
    }

    // MARK: Actions

    private func foldInAfterUse() {
        if settings.collapseAfterUse && !settings.collapsed {
            settings.collapsed = true
        }
    }

    @objc
    private func expandWidget(_ sender: Any?) {
        settings.collapsed = false
    }

    @objc
    private func collapseWidget(_ sender: Any?) {
        settings.collapsed = true
    }

    @objc
    private func previousTrack(_ sender: Any?) {
        service.send(.previous)
        foldInAfterUse()
    }

    @objc
    private func togglePlayPause(_ sender: Any?) {
        service.send(.togglePlayPause)
        foldInAfterUse()
    }

    @objc
    private func nextTrack(_ sender: Any?) {
        service.send(.next)
        foldInAfterUse()
    }

    @objc
    private func copyTrack(_ sender: Any?) {
        service.copySummary()
    }

    @objc
    private func openSettings(_ sender: Any?) {
        openSettingsHandler?()
    }

    @objc
    private func hideWidget(_ sender: Any?) {
        settings.showWidget = false
    }

    private func makeContextMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        func add(_ title: String, _ action: Selector, enabled: Bool = true) {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self
            item.isEnabled = enabled
            menu.addItem(item)
        }

        add("Previous", #selector(previousTrack(_:)))
        add(service.isPlaying ? "Pause" : "Play", #selector(togglePlayPause(_:)))
        add("Next", #selector(nextTrack(_:)))
        menu.addItem(.separator())
        add("Copy Artist and Title", #selector(copyTrack(_:)), enabled: service.hasTrack)
        menu.addItem(.separator())
        if settings.collapsed {
            add("Expand Widget", #selector(expandWidget(_:)))
        } else {
            add("Collapse Widget", #selector(collapseWidget(_:)))
        }
        add("Now Playing Settings…", #selector(openSettings(_:)))
        add("Hide Widget", #selector(hideWidget(_:)))
        return menu
    }
}
