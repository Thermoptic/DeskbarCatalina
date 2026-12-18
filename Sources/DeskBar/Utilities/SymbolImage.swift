import AppKit

/// SF Symbols need macOS 11. WinDock / Catalina: on macOS 11+ this returns the real
/// symbol; on 10.15 it returns a built-in AppKit template image or a small
/// hand-drawn template icon for the handful of symbols the taskbar uses.
enum SymbolImage {
    static func named(
        _ name: String,
        accessibilityDescription: String? = nil,
        pointSize: CGFloat? = nil
    ) -> NSImage? {
        if #available(macOS 11.0, *) {
            guard let image = NSImage(systemSymbolName: name, accessibilityDescription: accessibilityDescription) else {
                return nil
            }
            if let pointSize = pointSize {
                return image.withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: pointSize, weight: .semibold))
            }
            return image
        }

        let image = legacyImage(named: name)
        image?.accessibilityDescription = accessibilityDescription
        return image
    }

    private static func legacyImage(named name: String) -> NSImage? {
        switch name {
        case "gear":
            return builtIn(NSImage.actionTemplateName)
        case "square.grid.3x3.fill":
            return builtIn(NSImage.iconViewTemplateName)
        case "chevron.right":
            return builtIn(NSImage.goRightTemplateName)
        case "macwindow":
            return drawn(size: NSSize(width: 14, height: 14)) { rect in
                let frame = NSBezierPath(roundedRect: rect.insetBy(dx: 1.5, dy: 2.5), xRadius: 2, yRadius: 2)
                frame.lineWidth = 1.2
                frame.stroke()
                let titleBar = NSRect(x: rect.minX + 1.5, y: rect.maxY - 5.5, width: rect.width - 3, height: 1.2)
                NSBezierPath(rect: titleBar).fill()
            }
        case "chart.bar.xaxis":
            return drawn(size: NSSize(width: 14, height: 14)) { rect in
                let bars: [(CGFloat, CGFloat)] = [(2.5, 5), (6, 9), (9.5, 7)]
                for (x, height) in bars {
                    NSBezierPath(rect: NSRect(x: rect.minX + x, y: rect.minY + 3, width: 2.2, height: height)).fill()
                }
                NSBezierPath(rect: NSRect(x: rect.minX + 1, y: rect.minY + 1.5, width: rect.width - 2, height: 1)).fill()
            }
        default:
            // Hourglass frames belong to the removed Session Manager plugin.
            return nil
        }
    }

    private static func builtIn(_ name: NSImage.Name) -> NSImage? {
        guard let image = NSImage(named: name)?.copy() as? NSImage else {
            return nil
        }
        image.isTemplate = true
        return image
    }

    private static func drawn(size: NSSize, draw: @escaping (NSRect) -> Void) -> NSImage {
        let image = NSImage(size: size, flipped: false) { rect in
            NSColor.black.set()
            draw(rect)
            return true
        }
        image.isTemplate = true
        return image
    }
}
