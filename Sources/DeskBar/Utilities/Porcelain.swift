import AppKit

/// WinDock: colours and drawing of the three Porcelain themes (matte, off-white, teal accent).
/// Full A: edge to edge with recessed trays. Full B: edge to edge with raised keys.
/// Free: like Full A, but floating above the bottom edge.
enum Porcelain {
    /// Gap under a floating bar.
    static let floatingGap: CGFloat = 8
    static let floatingSideMargin: CGFloat = 12
    static let floatingCornerRadius: CGFloat = 16

    static func rgb(_ hex: Int, alpha: CGFloat = 1) -> NSColor {
        NSColor(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }

    static func includes(_ style: TaskbarThemeStyle) -> Bool {
        style == .porcelainFullA || style == .porcelainFullB || style == .porcelainFree
    }

    static var isCurrent: Bool {
        includes(TaskbarTheme.currentStyle)
    }

    static var usesRaisedKeys: Bool {
        TaskbarTheme.currentStyle == .porcelainFullB
    }

    static var ink: NSColor { rgb(0x4A4336) }
    static var activeInk: NSColor { usesRaisedKeys ? rgb(0x0B4A50) : rgb(0x06282C) }

    /// Resting fill of a widget button. An own colour from Settings replaces the default.
    static func buttonFill(for widget: TintedWidgetKind?) -> NSColor {
        if let widget = widget, let own = WidgetTint.color(for: widget) {
            return mix(rgb(0xF4F2ED), own, 0.20)
        }
        switch widget {
        case .systemResources: return rgb(0xD3E3EA)
        case .screenCapture: return rgb(0xEFE4D8)
        case .quickCommands: return rgb(0xEFDBE0)
        case .nowPlaying: return rgb(0xD8EBD9)
        case .desktops: return rgb(0xD6E8E5)
        case nil: return rgb(0xF4F2ED)
        }
    }

    /// The recessed tray behind a widget.
    static func trayFill(for widget: TintedWidgetKind?) -> NSColor {
        if let widget = widget, let own = WidgetTint.color(for: widget) {
            return mix(rgb(0xDCD9D2), own, 0.12)
        }
        switch widget {
        case .systemResources: return rgb(0xD8DBD9)
        case .screenCapture: return rgb(0xE0D9D0)
        default: return rgb(0xDCD9D2)
        }
    }

    private static func mix(_ base: NSColor, _ color: NSColor, _ fraction: CGFloat) -> NSColor {
        base.blended(withFraction: fraction, of: color) ?? base
    }

    /// Every tray and the clock chip have this height; keys are inset in their 28 pt button
    /// so there is the same 3 pt of tray on all four sides.
    static let trayHeight: CGFloat = 32
    static let trayPadding: CGFloat = 2
    static let keyInset: CGFloat = 1

    /// A button background: a small key with a crisp bevel, raised with a short shadow on
    /// Full B. `rect` is the button's bounds in a view that is `flipped` or not.
    static func drawKey(_ rect: NSRect, fill: NSColor, isPressed: Bool, flipped: Bool, isGel: Bool = false) {
        let keyRect = rect.insetBy(dx: keyInset, dy: keyInset)
        let path = NSBezierPath(roundedRect: keyRect, xRadius: 8, yRadius: 8)

        NSGraphicsContext.saveGraphicsState()
        if usesRaisedKeys && !isPressed {
            let shadow = NSShadow()
            shadow.shadowColor = rgb(0x3C3728, alpha: 0.28)
            shadow.shadowBlurRadius = 1.5
            shadow.shadowOffset = NSSize(width: 0, height: -1)
            shadow.set()
        }
        fill.setFill()
        path.fill()
        NSGraphicsContext.restoreGraphicsState()
        if isGel && !usesRaisedKeys {
            NSGradient(starting: rgb(0x68BCAE), ending: rgb(0x2C93A8))?.draw(in: path, angle: flipped ? 90 : -90)
        }

        let top = isPressed ? rgb(0x0B4A50, alpha: 0.30) : rgb(0xFFFFFF, alpha: 0.90)
        let bottom = isPressed ? rgb(0xFFFFFF, alpha: 0.35) : rgb(0x3C3728, alpha: 0.14)
        drawBevel(keyRect, radius: 8, top: top, bottom: bottom, flipped: flipped)
    }

    /// The teal gel of a hovered or active key, or the pale teal of the raised keys.
    static func activeKeyFill() -> NSColor {
        usesRaisedKeys ? rgb(0xCFE7E4) : rgb(0x4FA9AB)
    }

    /// A 1 pt ring just inside `rect`, shading from `top` to `bottom`.
    static func drawBevel(_ rect: NSRect, radius: CGFloat, top: NSColor, bottom: NSColor, flipped: Bool) {
        let ring = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        ring.append(NSBezierPath(roundedRect: rect.insetBy(dx: 1, dy: 1), xRadius: radius - 1, yRadius: radius - 1))
        ring.windingRule = .evenOdd
        NSGradient(starting: top, ending: bottom)?.draw(in: ring, angle: flipped ? 90 : -90)
    }

    /// A recessed tray: flat fill, a thin dark edge at the top and a light one at the bottom.
    static func drawTray(_ rect: NSRect, fill: NSColor, flipped: Bool = false) {
        fill.setFill()
        NSBezierPath(roundedRect: rect, xRadius: 10, yRadius: 10).fill()
        drawBevel(
            rect,
            radius: 10,
            top: rgb(0x3C3728, alpha: 0.24),
            bottom: rgb(0xFFFFFF, alpha: 0.85),
            flipped: flipped
        )
    }

    /// The raised light chip behind the clock.
    static func drawChip(_ rect: NSRect) {
        let path = NSBezierPath(roundedRect: rect, xRadius: 10, yRadius: 10)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = rgb(0x3C3728, alpha: 0.22)
        shadow.shadowBlurRadius = 2
        shadow.shadowOffset = NSSize(width: 0, height: -1)
        shadow.set()
        rgb(0xF6F4EF).setFill()
        path.fill()
        NSGraphicsContext.restoreGraphicsState()
        drawBevel(rect, radius: 10, top: rgb(0xFFFFFF), bottom: rgb(0x3C3728, alpha: 0.12), flipped: false)
    }
}

/// A plain button that wears a Porcelain key: set `keyFill` and keep the layer clear.
/// In the other themes `keyFill` is nil and the button behaves like any NSButton.
final class PorcelainKeyButton: NSButton {
    var keyFill: NSColor? {
        didSet { needsDisplay = true }
    }

    override func draw(_ dirtyRect: NSRect) {
        if let fill = keyFill {
            Porcelain.drawKey(bounds, fill: fill, isPressed: false, flipped: isFlipped)
        }
        super.draw(dirtyRect)
    }
}

/// A part of the taskbar that gets a recessed tray behind it in the Porcelain themes.
protocol PorcelainTrayContent: AnyObject {
    /// The visible views the tray has to surround.
    var porcelainTrayViews: [NSView] { get }
}
