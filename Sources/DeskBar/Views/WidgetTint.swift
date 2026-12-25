import AppKit

/// WinDock: an optional colour of its own for each slider widget, as a light tint behind its
/// buttons, so it is easy to see where one widget ends and the next begins.
enum TintedWidgetKind: String {
    case systemResources
    case screenCapture
    case quickCommands
    case nowPlaying
    case desktops
}

/// A widget whose buttons take that widget's colour. Buttons find it through their superviews.
protocol WidgetTinted: AnyObject {
    var tintedWidget: TintedWidgetKind { get }
}

enum WidgetTintColor: String, CaseIterable {
    case blue, teal, green, yellow, orange, red, pink, purple, indigo, brown, gray

    var title: String {
        rawValue.prefix(1).uppercased() + String(rawValue.dropFirst())
    }

    var color: NSColor {
        switch self {
        case .blue: return Self.rgb(0, 122, 255)
        case .teal: return Self.rgb(0, 180, 190)
        case .green: return Self.rgb(40, 180, 75)
        case .yellow: return Self.rgb(235, 190, 0)
        case .orange: return Self.rgb(255, 140, 0)
        case .red: return Self.rgb(235, 60, 50)
        case .pink: return Self.rgb(245, 60, 140)
        case .purple: return Self.rgb(160, 80, 215)
        case .indigo: return Self.rgb(88, 86, 214)
        case .brown: return Self.rgb(155, 115, 75)
        case .gray: return Self.rgb(125, 125, 130)
        }
    }

    private static func rgb(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat) -> NSColor {
        NSColor(srgbRed: red / 255, green: green / 255, blue: blue / 255, alpha: 1)
    }
}

enum WidgetTint {
    static let didChange = Notification.Name("windockWidgetTintDidChange")

    static func isEnabled(_ widget: TintedWidgetKind) -> Bool {
        UserDefaults.standard.bool(forKey: enabledKey(widget))
    }

    static func choice(_ widget: TintedWidgetKind) -> WidgetTintColor {
        let raw = UserDefaults.standard.string(forKey: colorKey(widget)) ?? ""
        return WidgetTintColor(rawValue: raw) ?? .blue
    }

    /// nil when the widget has no colour of its own (it then uses the accent colour).
    static func color(for widget: TintedWidgetKind) -> NSColor? {
        isEnabled(widget) ? choice(widget).color : nil
    }

    static func setEnabled(_ enabled: Bool, for widget: TintedWidgetKind) {
        UserDefaults.standard.set(enabled, forKey: enabledKey(widget))
        NotificationCenter.default.post(name: didChange, object: nil)
    }

    static func setChoice(_ choice: WidgetTintColor, for widget: TintedWidgetKind) {
        UserDefaults.standard.set(choice.rawValue, forKey: colorKey(widget))
        NotificationCenter.default.post(name: didChange, object: nil)
    }

    private static func enabledKey(_ widget: TintedWidgetKind) -> String {
        "windockWidgetTintOn.\(widget.rawValue)"
    }

    private static func colorKey(_ widget: TintedWidgetKind) -> String {
        "windockWidgetTintColor.\(widget.rawValue)"
    }
}

/// The "Own colour" checkbox and colour list shown in each widget's settings.
final class WidgetTintRow: NSStackView {
    private let widget: TintedWidgetKind
    private let checkbox = NSButton(checkboxWithTitle: "Own colour", target: nil, action: nil)
    private let popup = NSPopUpButton(frame: .zero, pullsDown: false)

    init(widget: TintedWidgetKind) {
        self.widget = widget
        super.init(frame: .zero)

        orientation = .horizontal
        alignment = .centerY
        distribution = .fill
        spacing = 12

        checkbox.target = self
        checkbox.action = #selector(enabledChanged(_:))
        checkbox.state = WidgetTint.isEnabled(widget) ? .on : .off
        checkbox.widthAnchor.constraint(equalToConstant: 160).isActive = true

        for choice in WidgetTintColor.allCases {
            popup.addItem(withTitle: choice.title)
            popup.lastItem?.image = Self.swatch(choice.color)
        }
        popup.selectItem(at: WidgetTintColor.allCases.firstIndex(of: WidgetTint.choice(widget)) ?? 0)
        popup.target = self
        popup.action = #selector(colorChanged(_:))
        popup.isEnabled = checkbox.state == .on
        popup.widthAnchor.constraint(equalToConstant: 160).isActive = true

        addArrangedSubview(checkbox)
        addArrangedSubview(popup)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private static func swatch(_ color: NSColor) -> NSImage {
        NSImage(size: NSSize(width: 12, height: 12), flipped: false) { rect in
            color.setFill()
            NSBezierPath(ovalIn: rect.insetBy(dx: 1, dy: 1)).fill()
            return true
        }
    }

    @objc
    private func enabledChanged(_ sender: NSButton) {
        popup.isEnabled = sender.state == .on
        WidgetTint.setEnabled(sender.state == .on, for: widget)
    }

    @objc
    private func colorChanged(_ sender: NSPopUpButton) {
        let choices = WidgetTintColor.allCases
        if choices.indices.contains(sender.indexOfSelectedItem) {
            WidgetTint.setChoice(choices[sender.indexOfSelectedItem], for: widget)
        }
    }
}
