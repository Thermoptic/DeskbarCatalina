import AppKit
import Combine

/// WinDock: clock (and optional date) at the right end of the taskbar.
///
/// The view's width is fixed for the current settings: it is measured from the widest
/// time and date strings the formatters can produce. A width that changed as the minutes
/// ticked would make the taskbar's width planner re-run every minute (and could make it
/// oscillate), so the width only changes when a clock setting changes.
final class ClockView: NSView {
    var preferredWidthDidChange: (() -> Void)?

    private static let horizontalPadding: CGFloat = 8
    private static let viewHeight: CGFloat = 32

    private let settings: TaskbarSettings
    private let timeLabel = NSTextField(labelWithString: "")
    private let dateLabel = NSTextField(labelWithString: "")
    private let stackView = NSStackView()
    private let timeFormatter = DateFormatter()
    private let dateFormatter = DateFormatter()
    private var contentWidth: CGFloat = 0
    private var timer: Timer?
    private var cancellables = Set<AnyCancellable>()

    init(settings: TaskbarSettings) {
        self.settings = settings
        super.init(frame: .zero)

        translatesAutoresizingMaskIntoConstraints = false
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
        updateToolTip()

        for label in [timeLabel, dateLabel] {
            label.alignment = .center
            label.textColor = .labelColor
            label.lineBreakMode = .byClipping
            label.setContentCompressionResistancePriority(.required, for: .horizontal)
        }

        stackView.orientation = .vertical
        stackView.alignment = .centerX
        stackView.spacing = 0
        stackView.translatesAutoresizingMaskIntoConstraints = false
        stackView.addArrangedSubview(timeLabel)
        stackView.addArrangedSubview(dateLabel)
        addSubview(stackView)
        NSLayoutConstraint.activate([
            stackView.centerXAnchor.constraint(equalTo: centerXAnchor),
            stackView.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])

        let clockSettingsChanged: [AnyPublisher<Void, Never>] = [
            settings.$showClock.map { _ in () }.eraseToAnyPublisher(),
            settings.$clockTimeFormat.map { _ in () }.eraseToAnyPublisher(),
            settings.$clockFont.map { _ in () }.eraseToAnyPublisher(),
            settings.$clockFontSize.map { _ in () }.eraseToAnyPublisher(),
            settings.$clockShowDate.map { _ in () }.eraseToAnyPublisher(),
            settings.$clockDateFormat.map { _ in () }.eraseToAnyPublisher()
        ]
        Publishers.MergeMany(clockSettingsChanged)
            .dropFirst(clockSettingsChanged.count)  // each @Published emits its current value on subscribe
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.applySettings(notify: true)
            }
            .store(in: &cancellables)

        applySettings(notify: false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        timer?.invalidate()
    }

    // MARK: Width

    func preferredContentWidth() -> CGFloat {
        isHidden ? 0 : contentWidth
    }

    override var intrinsicContentSize: NSSize {
        isHidden ? .zero : NSSize(width: contentWidth, height: Self.viewHeight)
    }

    // MARK: Settings

    private func applySettings(notify: Bool) {
        isHidden = !settings.showClock

        let font = Self.font(for: settings.clockFont, size: settings.clockFontSize)
        timeLabel.font = font
        dateLabel.font = font
        dateLabel.isHidden = !settings.clockShowDate

        Self.configureTimeFormatter(timeFormatter, format: settings.clockTimeFormat)
        Self.configureDateFormatter(dateFormatter, format: settings.clockDateFormat)

        contentWidth = measuredContentWidth(font: font)
        updateText()
        restartTimer()

        invalidateIntrinsicContentSize()
        superview?.needsLayout = true
        if notify {
            preferredWidthDidChange?()
        }
    }

    private func measuredContentWidth(font: NSFont) -> CGFloat {
        guard settings.showClock else {
            return 0
        }

        let attributes: [NSAttributedString.Key: Any] = [.font: font]
        func width(_ text: String) -> CGFloat {
            ceil((text as NSString).size(withAttributes: attributes).width)
        }

        var calendar = Calendar.current
        calendar.timeZone = TimeZone.current
        let sampleDay = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1)) ?? Date()

        // Widest time: every hour, with minutes covering the widest digits.
        var widest: CGFloat = 0
        for hour in 0..<24 {
            for minute in [0, 8, 18, 28, 38, 48, 58] {
                if let date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: sampleDay) {
                    widest = max(widest, width(timeFormatter.string(from: date)))
                }
            }
        }

        // Widest date: every day of a year covers all month and weekday names.
        if settings.clockShowDate {
            for dayOffset in 0..<366 {
                if let date = calendar.date(byAdding: .day, value: dayOffset, to: sampleDay) {
                    widest = max(widest, width(dateFormatter.string(from: date)))
                }
            }
        }

        // NSTextField adds a little inset around its text.
        return widest + 6 + Self.horizontalPadding * 2
    }

    // MARK: Ticking

    private func restartTimer() {
        timer?.invalidate()
        timer = nil
        guard settings.showClock else {
            return
        }

        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            self?.updateText()
        }
        timer.tolerance = 0.3
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private var toolTipDay: String?

    /// Hover text: full date and ISO week number, plus what the clicks do. Rebuilt when the
    /// day changes.
    private func updateToolTip() {
        let now = Date()
        let dayKey = Self.isoDayFormatter.string(from: now)
        guard dayKey != toolTipDay else {
            return
        }
        toolTipDay = dayKey
        let fullDate = DateFormatter()
        fullDate.locale = Locale.current
        fullDate.dateStyle = .full
        fullDate.timeStyle = .none
        var calendar = Calendar(identifier: .iso8601)
        calendar.locale = Locale.current
        let week = calendar.component(.weekOfYear, from: now)
        toolTip = "\(fullDate.string(from: now))\nWeek \(week)\n\nClick: open Calendar · ⌥-click: copy date (\(dayKey))"
    }

    private static let isoDayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private func updateText() {
        updateToolTip()
        let now = Date()
        let time = timeFormatter.string(from: now)
        if timeLabel.stringValue != time {
            timeLabel.stringValue = time
        }

        if settings.clockShowDate {
            let date = dateFormatter.string(from: now)
            if dateLabel.stringValue != date {
                dateLabel.stringValue = date
            }
        }
    }

    // MARK: Click

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.option) {
            copyDate()
            return
        }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.iCal") else {
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: configuration)
    }

    /// ⌥-click: today's date (yyyy-MM-dd) to the clipboard, with a short blink as feedback.
    private func copyDate() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(Self.isoDayFormatter.string(from: Date()), forType: .string)
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.12
            self.animator().alphaValue = 0.3
        }, completionHandler: {
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.25
                self.animator().alphaValue = 1
            }, completionHandler: nil)
        })
    }

    // MARK: Formats and fonts (also used by Settings for its menu titles)

    static func configureTimeFormatter(_ formatter: DateFormatter, format: ClockTimeFormat) {
        formatter.locale = Locale.current
        switch format {
        case .hour24:
            formatter.dateFormat = "HH:mm"
        case .hour12:
            formatter.dateFormat = "h:mm a"
        }
    }

    static func configureDateFormatter(_ formatter: DateFormatter, format: ClockDateFormat) {
        formatter.locale = Locale.current
        switch format {
        case .isoDate:
            formatter.dateFormat = "yyyy-MM-dd"
        case .dayMonthYear:
            formatter.dateFormat = "dd/MM/yyyy"
        case .monthDayYear:
            formatter.dateFormat = "MM/dd/yyyy"
        case .shortMonth:
            formatter.setLocalizedDateFormatFromTemplate("d MMM yyyy")
        case .weekdayShort:
            formatter.setLocalizedDateFormatFromTemplate("EEE d MMM")
        case .weekdayLong:
            formatter.setLocalizedDateFormatFromTemplate("EEEE d MMMM")
        }
    }

    static func example(for format: ClockTimeFormat) -> String {
        let formatter = DateFormatter()
        configureTimeFormatter(formatter, format: format)
        let sample = Calendar.current.date(bySettingHour: 13, minute: 45, second: 0, of: Date()) ?? Date()
        return formatter.string(from: sample)
    }

    static func example(for format: ClockDateFormat) -> String {
        let formatter = DateFormatter()
        configureDateFormatter(formatter, format: format)
        return formatter.string(from: Date())
    }

    static func title(for font: ClockFont) -> String {
        switch font {
        case .system: return "System"
        case .systemMonospacedDigits: return "System (even digits)"
        case .helveticaNeue: return "Helvetica Neue"
        case .avenirNext: return "Avenir Next"
        case .futura: return "Futura"
        case .menlo: return "Menlo"
        case .georgia: return "Georgia"
        case .courier: return "Courier"
        }
    }

    static func font(for choice: ClockFont, size: CGFloat) -> NSFont {
        let fallback = NSFont.systemFont(ofSize: size)
        switch choice {
        case .system:
            return fallback
        case .systemMonospacedDigits:
            return NSFont.monospacedDigitSystemFont(ofSize: size, weight: .regular)
        case .helveticaNeue:
            return NSFont(name: "HelveticaNeue", size: size) ?? fallback
        case .avenirNext:
            return NSFont(name: "AvenirNext-Regular", size: size) ?? fallback
        case .futura:
            return NSFont(name: "Futura-Medium", size: size) ?? fallback
        case .menlo:
            return NSFont(name: "Menlo-Regular", size: size) ?? fallback
        case .georgia:
            return NSFont(name: "Georgia", size: size) ?? fallback
        case .courier:
            return NSFont(name: "Courier", size: size) ?? fallback
        }
    }
}
