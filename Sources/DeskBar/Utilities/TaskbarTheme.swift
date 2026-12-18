import AppKit

/// WinDock look: a light, Dock-like taskbar that follows the system appearance
/// (light glass in Light mode, dark glass in Dark mode), with a thin outline.
enum TaskbarTheme {
    /// Translucent, wallpaper-tinted material, close to the Catalina Dock.
    static let backgroundMaterial: NSVisualEffectView.Material = .sidebar

    static let outlineWidth: CGFloat = 1

    /// Light rim in Light mode (as on the Dock), faint light rim in Dark mode.
    static let outlineColor = NSColor(name: nil) { appearance in
        if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
            return NSColor(white: 1, alpha: 0.18)
        }
        return NSColor(white: 1, alpha: 0.65)
    }

    /// Hover / track fills that read on both light and dark glass
    /// (labelColor is near-black in Light mode and near-white in Dark mode).
    static func subtleFill(_ alpha: CGFloat) -> NSColor {
        NSColor.labelColor.withAlphaComponent(alpha)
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
