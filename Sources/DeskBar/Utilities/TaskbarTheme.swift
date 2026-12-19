import AppKit
import QuartzCore

/// WinDock look. Every colour and material the themes use lives here, so the look
/// can be tweaked in one place.
enum TaskbarTheme {
    // MARK: Taskbar background

    static func backgroundMaterial(for style: TaskbarThemeStyle) -> NSVisualEffectView.Material {
        switch style {
        case .lightGlass:
            return .sidebar           // translucent, wallpaper-tinted, like the Dock
        case .macOSGray:
            return .windowBackground  // opaque; the gradient view paints on top
        case .darkGlass:
            return .hudWindow         // original DeskBar
        }
    }

    /// Appearance forced on the taskbar content. nil follows the system (Light/Dark mode).
    static func appearance(for style: TaskbarThemeStyle) -> NSAppearance? {
        switch style {
        case .lightGlass, .darkGlass:
            return nil
        case .macOSGray:
            return NSAppearance(named: .aqua)
        }
    }

    /// Top-to-bottom gradient of a Catalina title bar; nil means no gradient (glass themes).
    static func backgroundGradient(for style: TaskbarThemeStyle) -> (top: NSColor, bottom: NSColor)? {
        switch style {
        case .macOSGray:
            return (NSColor(calibratedWhite: 0.915, alpha: 1), NSColor(calibratedWhite: 0.835, alpha: 1))
        case .lightGlass, .darkGlass:
            return nil
        }
    }

    /// Fill for the rounded layouts (Compact, Full Width Rounded). There the bar draws its
    /// own translucent background, because the window-server blur behind an
    /// NSVisualEffectView stays square on macOS 10.15 whatever mask is used.
    static func roundedFill(for style: TaskbarThemeStyle, isDark: Bool) -> (top: NSColor, bottom: NSColor)? {
        switch style {
        case .lightGlass:
            return isDark
                ? (NSColor(white: 0.22, alpha: 0.86), NSColor(white: 0.18, alpha: 0.86))
                : (NSColor(white: 1, alpha: 0.72), NSColor(white: 0.97, alpha: 0.68))
        case .darkGlass:
            return (NSColor(white: 0.16, alpha: 0.88), NSColor(white: 0.11, alpha: 0.88))
        case .macOSGray:
            return backgroundGradient(for: style)
        }
    }

    static let outlineWidth: CGFloat = 1

    /// Outer hairline, drawn on the bar's edge. Like the Catalina Dock: a dark outline
    /// that separates the bar from the wallpaper.
    static func outlineColor(for style: TaskbarThemeStyle) -> NSColor {
        switch style {
        case .lightGlass:
            return NSColor(name: nil) { appearance in
                if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
                    return NSColor(white: 0, alpha: 0.55)
                }
                return NSColor(white: 0, alpha: 0.22)
            }
        case .macOSGray:
            return NSColor(calibratedWhite: 0.69, alpha: 1)  // title-bar separator grey
        case .darkGlass:
            return NSColor(white: 0, alpha: 0.5)
        }
    }

    /// Inner highlight, 1 px inside the outline. The Dock has a faint light rim here.
    static func innerRimColor(for style: TaskbarThemeStyle) -> NSColor {
        switch style {
        case .lightGlass:
            return NSColor(name: nil) { appearance in
                if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
                    return NSColor(white: 1, alpha: 0.14)
                }
                return NSColor(white: 1, alpha: 0.35)
            }
        case .macOSGray:
            return NSColor(white: 1, alpha: 0.55)  // title-bar top highlight
        case .darkGlass:
            return NSColor(white: 1, alpha: 0.12)
        }
    }

    // MARK: Task buttons

    /// Fill and border of a task button in the macOS grey theme, styled like the light
    /// toolbar buttons in a Catalina title bar.
    static func grayButtonColors(
        isActive: Bool,
        isHovered: Bool,
        needsAttention: Bool
    ) -> (fill: NSColor, border: NSColor) {
        if isActive {
            // Pressed / toggled toolbar button.
            return (NSColor(calibratedWhite: 0.80, alpha: 1), NSColor(calibratedWhite: 0.60, alpha: 1))
        }
        if needsAttention {
            return (NSColor(calibratedRed: 1.0, green: 0.88, blue: 0.70, alpha: 1), NSColor(calibratedWhite: 0.66, alpha: 1))
        }
        if isHovered {
            return (NSColor(calibratedWhite: 1.0, alpha: 1), NSColor(calibratedWhite: 0.70, alpha: 1))
        }
        return (NSColor(calibratedWhite: 0.975, alpha: 1), NSColor(calibratedWhite: 0.76, alpha: 1))
    }

    /// Hover / track fills that read on both light and dark glass
    /// (labelColor is near-black in Light mode and near-white in Dark mode).
    static func subtleFill(_ alpha: CGFloat) -> NSColor {
        NSColor.labelColor.withAlphaComponent(alpha)
    }
}

/// Paints the title-bar gradient behind the taskbar content in the macOS grey theme.
final class TaskbarThemeBackgroundView: NSView {
    private let gradientLayer = CAGradientLayer()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer = gradientLayer
        // Layer y grows upwards on macOS: start at the top edge, end at the bottom.
        gradientLayer.startPoint = CGPoint(x: 0.5, y: 1)
        gradientLayer.endPoint = CGPoint(x: 0.5, y: 0)
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func apply(_ gradient: (top: NSColor, bottom: NSColor)?) {
        guard let gradient = gradient else {
            isHidden = true
            return
        }
        gradientLayer.colors = [gradient.top.cgColor, gradient.bottom.cgColor]
        isHidden = false
    }

    // Purely decorative: never intercept clicks meant for the taskbar.
    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}

extension NSView {
    /// `NSColor.cgColor` resolves dynamic colours against the *current* appearance;
    /// resolve against this view's appearance instead. (`performAsCurrentDrawingAppearance`
    /// would do this but needs macOS 11.)
    func resolvedCGColor(_ color: NSColor) -> CGColor {
        let previousAppearance = NSAppearance.current
        NSAppearance.current = effectiveAppearance
        defer { NSAppearance.current = previousAppearance }
        return color.cgColor
    }
}

extension NSWindow {
    func resolvedCGColor(_ color: NSColor) -> CGColor {
        let previousAppearance = NSAppearance.current
        NSAppearance.current = effectiveAppearance
        defer { NSAppearance.current = previousAppearance }
        return color.cgColor
    }
}
