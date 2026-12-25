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

    /// Fill of a hovered or active button: a teal gel, or a pressed pale teal on raised keys.
    static func activeFill(height: CGFloat) -> NSColor {
        if usesRaisedKeys {
            return rgb(0xCFE7E4)
        }
        return TaskbarTheme.gelPattern([rgb(0x68BCAE), rgb(0x2C93A8)], height: height)
    }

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

    /// The soft drop shadow under a raised key; nil for the other themes.
    static func keyShadow() -> NSShadow? {
        guard usesRaisedKeys else {
            return nil
        }
        let shadow = NSShadow()
        shadow.shadowColor = rgb(0x3C3728, alpha: 0.30)
        shadow.shadowBlurRadius = 3
        shadow.shadowOffset = NSSize(width: 0, height: -2)
        return shadow
    }

    /// A tray with a soft inner shadow along its top edge.
    static func drawTray(_ rect: NSRect, fill: NSColor) {
        let path = NSBezierPath(roundedRect: rect, xRadius: 11, yRadius: 11)
        fill.setFill()
        path.fill()

        NSGraphicsContext.saveGraphicsState()
        path.addClip()
        let shadow = NSShadow()
        shadow.shadowColor = rgb(0x3C3728, alpha: 0.30)
        shadow.shadowBlurRadius = 4
        shadow.shadowOffset = NSSize(width: 0, height: -2)
        shadow.set()
        // A frame around the tray, outside the clip: only its shadow falls inside.
        let frame = NSBezierPath(rect: rect.insetBy(dx: -10, dy: -10))
        frame.append(path.reversed)
        NSColor.black.setFill()
        frame.fill()
        NSGraphicsContext.restoreGraphicsState()
    }

    /// The raised light chip behind the clock.
    static func drawChip(_ rect: NSRect) {
        let path = NSBezierPath(roundedRect: rect, xRadius: 10, yRadius: 10)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = rgb(0x3C3728, alpha: 0.25)
        shadow.shadowBlurRadius = 4
        shadow.shadowOffset = NSSize(width: 0, height: -1)
        shadow.set()
        rgb(0xF6F4EF).setFill()
        path.fill()
        NSGraphicsContext.restoreGraphicsState()
    }
}

/// A part of the taskbar that gets a recessed tray behind it in the Porcelain themes.
protocol PorcelainTrayContent: AnyObject {
    /// The visible views the tray has to surround.
    var porcelainTrayViews: [NSView] { get }
}
