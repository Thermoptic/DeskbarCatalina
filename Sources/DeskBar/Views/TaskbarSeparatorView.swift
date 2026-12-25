import AppKit

/// WinDock: thin vertical separator line between taskbar zones ("Show separator lines" in
/// Settings > Appearance). It always takes the same width, padding included, so turning
/// the line on or off never changes the layout; only the line itself is drawn or not.
final class TaskbarSeparatorView: NSView {
    /// Width of the whole slot: padding + 1 pt line + padding.
    static let slotWidth: CGFloat = 13
    private static let lineHeight: CGFloat = 18

    var isLineVisible = false {
        didSet {
            if isLineVisible != oldValue {
                needsDisplay = true
            }
        }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: Self.slotWidth),
            heightAnchor.constraint(equalToConstant: Self.lineHeight)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: Self.slotWidth, height: Self.lineHeight)
    }

    override func draw(_ dirtyRect: NSRect) {
        // The Porcelain themes separate the parts with their trays, not with lines.
        guard isLineVisible, !Porcelain.isCurrent else {
            return
        }
        // Light line: follows Light/Dark appearance through labelColor.
        NSColor.labelColor.withAlphaComponent(0.16).setFill()
        let x = floor((bounds.width - 1) / 2)
        NSRect(x: x, y: bounds.minY, width: 1, height: bounds.height).fill()
    }
}
