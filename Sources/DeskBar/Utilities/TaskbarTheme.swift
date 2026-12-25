import AppKit
import QuartzCore

/// WinDock look. Every colour and material the themes use lives here, so the look
/// can be tweaked in one place.
enum TaskbarTheme {
    // MARK: macOS accent colour

    /// The macOS accent colour (System Preferences > General) while the current theme is set
    /// to use it; nil = the theme's own colours. `TaskbarSettings` keeps this up to date.
    static var accentOverride: NSColor?

    /// The theme in use, for views that have no access to the settings.
    static var currentStyle: TaskbarThemeStyle = .macOSGray

    /// How far the bar floats above the bottom edge.
    static func floatingGap(for style: TaskbarThemeStyle) -> CGFloat {
        style == .porcelainFree ? Porcelain.floatingGap : 0
    }

    /// A coloured line along the top of the bar; nil = none.
    static func topLine(for style: TaskbarThemeStyle) -> NSColor? {
        style == .porcelainFullB ? Porcelain.rgb(0x4AA9AB) : nil
    }

    /// Themes that can take the accent colour: those with a coloured active window.
    static func supportsAccent(_ style: TaskbarThemeStyle) -> Bool {
        switch style {
        case .yellowTab, .brushedMetal, .bondiBlue, .aeroGlass:
            return true
        case .lightGlass, .macOSGray, .darkGlass, .bondiCrystal, .porcelainFullA, .porcelainFullB, .porcelainFree:
            return false
        }
    }

    private static func hsb(of color: NSColor) -> (h: CGFloat, s: CGFloat, b: CGFloat)? {
        guard let rgb = color.usingColorSpace(.sRGB) else {
            return nil
        }
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 0
        rgb.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
        return (hue, saturation, brightness)
    }

    /// The same hue, with saturation and brightness scaled.
    static func shade(of color: NSColor, saturation: CGFloat = 1, brightness: CGFloat) -> NSColor {
        guard let parts = hsb(of: color) else {
            return color
        }
        return NSColor(
            calibratedHue: parts.h,
            saturation: min(1, parts.s * saturation),
            brightness: min(1, parts.b * brightness),
            alpha: 1
        )
    }

    /// The accent hue as a glass tint; saturation is scaled, brightness is absolute.
    /// Falls back to the given colour when no accent is set.
    static func glassTint(saturation: CGFloat, brightness: CGFloat, alpha: CGFloat, fallback: NSColor) -> NSColor {
        guard let accent = accentOverride, let parts = hsb(of: accent) else {
            return fallback
        }
        return NSColor(
            calibratedHue: parts.h,
            saturation: min(1, parts.s * saturation),
            brightness: brightness,
            alpha: alpha
        )
    }

    /// Dark text on a light colour, white text on a dark one.
    static func contrastingTitle(on color: NSColor) -> NSColor {
        guard let rgb = color.usingColorSpace(.sRGB) else {
            return .white
        }
        let luminance = 0.299 * rgb.redComponent + 0.587 * rgb.greenComponent + 0.114 * rgb.blueComponent
        return luminance > 0.62 ? NSColor(calibratedWhite: 0.12, alpha: 1) : .white
    }

    // MARK: Taskbar background

    static func backgroundMaterial(for style: TaskbarThemeStyle) -> NSVisualEffectView.Material {
        switch style {
        case .lightGlass:
            return .sidebar           // translucent, wallpaper-tinted, like the Dock
        case .macOSGray, .porcelainFullA, .porcelainFullB, .porcelainFree:
            return .windowBackground  // opaque; the gradient view paints on top
        case .darkGlass:
            return .hudWindow         // original DeskBar
        case .brushedMetal, .yellowTab, .bondiBlue:
            return .windowBackground  // opaque; the gradient view paints on top
        case .bondiCrystal:
            return .sidebar           // light frosted glass under a milky tint
        case .aeroGlass:
            return .hudWindow         // dark blur; the gradient adds the blue tint and gloss
        }
    }

    /// Appearance forced on the taskbar content. nil follows the system (Light/Dark mode).
    static func appearance(for style: TaskbarThemeStyle) -> NSAppearance? {
        switch style {
        case .lightGlass:
            return nil
        case .macOSGray:
            return NSAppearance(named: .aqua)
        case .darkGlass, .aeroGlass, .bondiBlue:
            // Always dark, also when macOS runs in Light mode: white text and light icons
            // (template images and labelColor follow this appearance).
            return NSAppearance(named: .darkAqua)
        case .brushedMetal, .yellowTab, .bondiCrystal, .porcelainFullA, .porcelainFullB, .porcelainFree:
            return NSAppearance(named: .aqua)
        }
    }

    /// Top-to-bottom gradient of a Catalina title bar; nil means no gradient (glass themes).
    static func backgroundGradient(for style: TaskbarThemeStyle) -> (top: NSColor, bottom: NSColor)? {
        switch style {
        case .macOSGray:
            return (NSColor(calibratedWhite: 0.915, alpha: 1), NSColor(calibratedWhite: 0.835, alpha: 1))
        case .darkGlass:
            // Smoky tint over the dark blur, like the Windows 10/11 dark taskbar
            // (near-black #1C1C1C-ish glass with the wallpaper faintly showing through).
            return (NSColor(calibratedRed: 0.13, green: 0.13, blue: 0.14, alpha: 0.62),
                    NSColor(calibratedRed: 0.09, green: 0.09, blue: 0.10, alpha: 0.70))
        case .brushedMetal:
            return (NSColor(calibratedWhite: 0.85, alpha: 1), NSColor(calibratedWhite: 0.70, alpha: 1))
        case .yellowTab:
            return (NSColor(calibratedWhite: 0.925, alpha: 1), NSColor(calibratedWhite: 0.825, alpha: 1))
        case .bondiBlue:
            return (Bondi.light, Bondi.dark)
        case .bondiCrystal:
            return (NSColor(white: 1, alpha: 0.62), NSColor(calibratedRed: 0.90, green: 0.93, blue: 0.95, alpha: 0.50))
        case .aeroGlass:
            // Glossy top, deep blue-teal bottom over the dark blur.
            return (glassTint(saturation: 0.45, brightness: 0.93, alpha: 0.34,
                              fallback: NSColor(calibratedRed: 0.62, green: 0.78, blue: 0.92, alpha: 0.34)),
                    glassTint(saturation: 1.0, brightness: 0.22, alpha: 0.62,
                              fallback: NSColor(calibratedRed: 0.04, green: 0.12, blue: 0.20, alpha: 0.62)))
        case .porcelainFullA, .porcelainFree:
            return (Porcelain.rgb(0xE8E6E0), Porcelain.rgb(0xE8E6E0))
        case .porcelainFullB:
            return (Porcelain.rgb(0xF3F2EE), Porcelain.rgb(0xE2E0D9))
        case .lightGlass:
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
            return (NSColor(calibratedRed: 0.15, green: 0.15, blue: 0.16, alpha: 0.90),
                    NSColor(calibratedRed: 0.10, green: 0.10, blue: 0.11, alpha: 0.92))
        case .macOSGray, .brushedMetal, .yellowTab, .bondiBlue, .porcelainFullA, .porcelainFullB, .porcelainFree:
            return backgroundGradient(for: style)
        case .bondiCrystal:
            return (NSColor(white: 1, alpha: 0.86), NSColor(calibratedRed: 0.91, green: 0.94, blue: 0.96, alpha: 0.80))
        case .aeroGlass:
            return (glassTint(saturation: 0.55, brightness: 0.78, alpha: 0.82,
                              fallback: NSColor(calibratedRed: 0.42, green: 0.60, blue: 0.76, alpha: 0.82)),
                    glassTint(saturation: 1.0, brightness: 0.26, alpha: 0.88,
                              fallback: NSColor(calibratedRed: 0.06, green: 0.15, blue: 0.24, alpha: 0.88)))
        }
    }

    static let outlineWidth: CGFloat = 1

    /// Outer hairline, drawn on the bar's edge. Like the Catalina Dock: a dark outline
    /// that separates the bar from the wallpaper.
    static func outlineColor(for style: TaskbarThemeStyle) -> NSColor {
        switch style {
        case .porcelainFullA, .porcelainFree:
            return NSColor(white: 1, alpha: 1)
        case .porcelainFullB:
            return NSColor.clear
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
            return NSColor(white: 0, alpha: 0.65)
        case .brushedMetal:
            return NSColor(calibratedWhite: 0.54, alpha: 1)
        case .yellowTab:
            return NSColor(calibratedWhite: 0.60, alpha: 1)
        case .aeroGlass:
            return glassTint(saturation: 1.0, brightness: 0.10, alpha: 0.75,
                             fallback: NSColor(calibratedRed: 0.02, green: 0.06, blue: 0.10, alpha: 0.75))
        case .bondiBlue:
            return Bondi.outline
        case .bondiCrystal:
            return NSColor(calibratedRed: 0.45, green: 0.52, blue: 0.58, alpha: 0.55)
        }
    }

    /// Inner highlight, 1 px inside the outline. The Dock has a faint light rim here.
    static func innerRimColor(for style: TaskbarThemeStyle) -> NSColor {
        switch style {
        case .porcelainFullA, .porcelainFullB, .porcelainFree:
            return NSColor.clear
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
            return NSColor(white: 1, alpha: 0.09)   // faint top highlight, as on dark glass
        case .brushedMetal, .yellowTab:
            return NSColor(white: 1, alpha: 0.75)
        case .aeroGlass:
            return NSColor(white: 1, alpha: 0.45)   // bright glass edge
        case .bondiBlue:
            return NSColor(white: 1, alpha: 0.55)
        case .bondiCrystal:
            return NSColor(white: 1, alpha: 0.95)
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

    /// Dark glass task buttons, Windows 11 style: a soft light "pill" for the active
    /// window with a hairline border, a fainter fill on hover.
    static func darkButtonColors(
        isActive: Bool,
        isHovered: Bool,
        needsAttention: Bool
    ) -> (fill: NSColor, border: NSColor) {
        if isActive {
            return (NSColor(white: 1, alpha: isHovered ? 0.17 : 0.13), NSColor(white: 1, alpha: 0.10))
        }
        if needsAttention {
            return (NSColor.systemOrange.withAlphaComponent(0.28), NSColor.systemOrange.withAlphaComponent(0.35))
        }
        if isHovered {
            return (NSColor(white: 1, alpha: 0.08), NSColor(white: 1, alpha: 0.05))
        }
        return (NSColor.clear, NSColor.clear)
    }

    /// Dark glass title text: near-white, dimmed for minimized / hidden windows.
    static func darkTitleColor(isDimmed: Bool) -> NSColor {
        isDimmed ? NSColor(white: 1, alpha: 0.55) : NSColor(white: 0.97, alpha: 1)
    }

    /// Button fill and border for themes with their own button look; nil = the default
    /// (accent-tinted active, subtle hover).
    static func buttonColors(
        for style: TaskbarThemeStyle,
        isActive: Bool,
        isHovered: Bool,
        needsAttention: Bool,
        height: CGFloat = 32
    ) -> (fill: NSColor, border: NSColor)? {
        switch style {
        case .porcelainFullA, .porcelainFree, .porcelainFullB:
            let raised = style == .porcelainFullB
            if isActive {
                if raised {
                    return (Porcelain.rgb(0xCFE7E4), Porcelain.rgb(0x7FB5B0))
                }
                let gel = gelPattern([Porcelain.rgb(0x68BCAE), Porcelain.rgb(0x2C93A8)], height: height)
                return (gel, Porcelain.rgb(0x2C8395))
            }
            if needsAttention {
                return (Porcelain.rgb(0xF6D7A8), Porcelain.rgb(0xD2A866))
            }
            if isHovered {
                return (Porcelain.rgb(0xF9F8F5), Porcelain.rgb(0xCFCCC4))
            }
            if raised {
                return (Porcelain.rgb(0xF6F4EF), Porcelain.rgb(0xCFCCC4))
            }
            return (Porcelain.rgb(0xDEDBD4), Porcelain.rgb(0xD2CFC7))
        case .lightGlass:
            return nil
        case .bondiBlue:
            // Light text and icons on the teal plastic: a deep-blue candy gel for the active
            // window, clear white glass for the others.
            if isActive {
                let stops = [Bondi.glow, Bondi.base, Bondi.dark, Bondi.base]
                return (gelPattern(stops, height: height), Bondi.deepBorder)
            }
            if needsAttention {
                return (NSColor(calibratedRed: 0.95, green: 0.55, blue: 0.15, alpha: 0.85), NSColor(white: 1, alpha: 0.40))
            }
            return (NSColor(white: 1, alpha: isHovered ? 0.26 : 0.12), NSColor(white: 1, alpha: 0.38))
        case .bondiCrystal:
            if isActive {
                // Ice gel: bright top, frosted middle, light bottom.
                let stops = [NSColor(white: 1, alpha: 1), NSColor(calibratedRed: 0.91, green: 0.94, blue: 0.96, alpha: 1),
                             NSColor(calibratedRed: 0.78, green: 0.83, blue: 0.88, alpha: 1), NSColor(calibratedRed: 0.95, green: 0.97, blue: 0.98, alpha: 1)]
                return (gelPattern(stops, height: height), NSColor(calibratedRed: 0.50, green: 0.57, blue: 0.64, alpha: 1))
            }
            if needsAttention {
                return (NSColor(calibratedRed: 1.0, green: 0.86, blue: 0.62, alpha: 1), NSColor(white: 0, alpha: 0.30))
            }
            // Milky white pill with fine horizontal pinstripes.
            let stripe = isHovered ? NSColor(white: 0.975, alpha: 1) : NSColor(calibratedRed: 0.91, green: 0.93, blue: 0.95, alpha: 1)
            return (pinstripePattern(NSColor(white: 1, alpha: 1), stripe, vertical: false), NSColor(white: 0, alpha: 0.24))
        case .macOSGray:
            return grayButtonColors(isActive: isActive, isHovered: isHovered, needsAttention: needsAttention)
        case .darkGlass:
            return darkButtonColors(isActive: isActive, isHovered: isHovered, needsAttention: needsAttention)
        case .brushedMetal:
            // Metal pills; the active window is Aqua blue gel.
            if isActive {
                if let accent = accentOverride {
                    return (accent, shade(of: accent, brightness: 0.72))
                }
                return (NSColor(calibratedRed: 0.24, green: 0.55, blue: 0.95, alpha: 1),
                        NSColor(calibratedRed: 0.12, green: 0.37, blue: 0.75, alpha: 1))
            }
            if needsAttention {
                return (NSColor(calibratedRed: 1.0, green: 0.85, blue: 0.62, alpha: 1), NSColor(calibratedWhite: 0.50, alpha: 1))
            }
            return (NSColor(calibratedWhite: isHovered ? 0.97 : 0.90, alpha: 1), NSColor(calibratedWhite: 0.56, alpha: 1))
        case .yellowTab:
            // Square grey tabs; the active window is the yellow tab.
            if isActive {
                if let accent = accentOverride {
                    return (accent, shade(of: accent, brightness: 0.55))
                }
                return (NSColor(calibratedRed: 1.0, green: 0.80, blue: 0.0, alpha: 1),
                        NSColor(calibratedRed: 0.54, green: 0.43, blue: 0.0, alpha: 1))
            }
            if needsAttention {
                return (NSColor(calibratedRed: 1.0, green: 0.90, blue: 0.51, alpha: 1), NSColor(calibratedRed: 0.54, green: 0.43, blue: 0.0, alpha: 1))
            }
            return (NSColor(calibratedWhite: isHovered ? 0.98 : 0.93, alpha: 1), NSColor(calibratedWhite: 0.60, alpha: 1))
        case .aeroGlass:
            // Glass tiles with a bright edge; the active one glows.
            if isActive {
                let glow = glassTint(saturation: 0.50, brightness: 1.0, alpha: isHovered ? 0.40 : 0.34,
                                     fallback: NSColor(calibratedRed: 0.78, green: 0.90, blue: 1.0, alpha: isHovered ? 0.36 : 0.30))
                let edge = glassTint(saturation: 0.25, brightness: 1.0, alpha: 0.70,
                                     fallback: NSColor(white: 1, alpha: 0.60))
                return (glow, edge)
            }
            if needsAttention {
                return (NSColor.systemOrange.withAlphaComponent(0.35), NSColor.systemOrange.withAlphaComponent(0.6))
            }
            if isHovered {
                return (NSColor(white: 1, alpha: 0.16), NSColor(white: 1, alpha: 0.35))
            }
            return (NSColor(white: 1, alpha: 0.07), NSColor(white: 1, alpha: 0.20))
        }
    }

    /// Title colour for themes that set their own; nil = the system label colours.
    static func titleColor(for style: TaskbarThemeStyle, isActive: Bool, isDimmed: Bool) -> NSColor? {
        switch style {
        case .porcelainFullA, .porcelainFullB, .porcelainFree:
            if isDimmed {
                return Porcelain.rgb(0x4A4336, alpha: 0.6)
            }
            if isActive {
                return Porcelain.rgb(style == .porcelainFullB ? 0x0B4A50 : 0x06282C)
            }
            return Porcelain.rgb(0x4A4336)
        case .lightGlass, .macOSGray:
            return nil
        case .darkGlass, .aeroGlass:
            return darkTitleColor(isDimmed: isDimmed)
        case .brushedMetal:
            if isActive && !isDimmed {
                if let accent = accentOverride {
                    return contrastingTitle(on: accent)
                }
                return .white
            }
            return NSColor(calibratedWhite: isDimmed ? 0.40 : 0.13, alpha: 1)
        case .yellowTab:
            if isActive && !isDimmed, let accent = accentOverride {
                return contrastingTitle(on: accent)
            }
            return NSColor(calibratedWhite: isDimmed ? 0.42 : 0.12, alpha: 1)
        case .bondiBlue:
            return darkTitleColor(isDimmed: isDimmed)
        case .bondiCrystal:
            return NSColor(calibratedRed: 0.11, green: 0.15, blue: 0.20, alpha: isDimmed ? 0.55 : 1)
        }
    }

    /// Corner radius of task buttons per theme (nil = the default).
    static func buttonCornerRadius(for style: TaskbarThemeStyle) -> CGFloat? {
        switch style {
        case .brushedMetal:
            return 11
        case .yellowTab:
            return 0
        case .aeroGlass:
            return 4
        case .bondiBlue, .bondiCrystal:
            return 12   // pill
        case .porcelainFullA, .porcelainFullB, .porcelainFree:
            return 9
        case .lightGlass, .macOSGray, .darkGlass:
            return nil
        }
    }

    /// Vertical ribs drawn over the taskbar fill (iMac G3 plastic); nil = none.
    static func ribs(for style: TaskbarThemeStyle) -> NSColor? {
        switch style {
        case .bondiBlue:
            return pinstripePattern(NSColor(white: 1, alpha: 0.22), NSColor.clear, vertical: true)
        case .bondiCrystal:
            return pinstripePattern(NSColor(calibratedRed: 0.55, green: 0.62, blue: 0.68, alpha: 0.10), NSColor.clear, vertical: true)
        default:
            return nil
        }
    }

    /// Bondi Blue palette.
    /// With the macOS accent colour switched on, the whole plastic takes its hue (like the
    /// iMac G3 flavours: blueberry, strawberry, lime, grape, tangerine, graphite).
    enum Bondi {
        private static func accentParts() -> (h: CGFloat, s: CGFloat, b: CGFloat)? {
            guard let accent = TaskbarTheme.accentOverride else {
                return nil
            }
            return TaskbarTheme.hsb(of: accent)
        }

        private static func tone(_ saturation: CGFloat, _ brightness: CGFloat, fallback: NSColor) -> NSColor {
            guard let parts = accentParts() else {
                return fallback
            }
            return NSColor(
                calibratedHue: parts.h,
                saturation: min(1, parts.s * saturation),
                brightness: brightness,
                alpha: 1
            )
        }

        private static func baseBrightness() -> CGFloat {
            min(accentParts()?.b ?? 0.714, 0.75)
        }

        static var light: NSColor {
            tone(0.45, 0.90, fallback: NSColor(calibratedRed: 0.50, green: 0.83, blue: 0.89, alpha: 1))   // #7FD3E3
        }
        static var base: NSColor {
            tone(1, baseBrightness(), fallback: NSColor(calibratedRed: 0.0, green: 0.584, blue: 0.714, alpha: 1))   // #0095B6
        }
        static var dark: NSColor {
            tone(1, baseBrightness() * 0.71, fallback: NSColor(calibratedRed: 0.0, green: 0.416, blue: 0.51, alpha: 1))    // #006A82
        }
        /// Bright top of the active window's gel.
        static var glow: NSColor {
            tone(0.55, 0.88, fallback: NSColor(calibratedRed: 0.42, green: 0.80, blue: 0.88, alpha: 1))
        }
        static var deepBorder: NSColor {
            tone(1, baseBrightness() * 0.48, fallback: NSColor(calibratedRed: 0.0, green: 0.27, blue: 0.34, alpha: 1))
        }
        static var outline: NSColor {
            tone(1, baseBrightness() * 0.57, fallback: NSColor(calibratedRed: 0.0, green: 0.33, blue: 0.41, alpha: 1))
        }
    }

    /// 1 px line + 3 px gap (vertical ribs) or 1 px / 1 px (horizontal pinstripes),
    /// as a pattern colour that layers tile.
    static func pinstripePattern(_ line: NSColor, _ gap: NSColor, vertical: Bool) -> NSColor {
        let size = vertical ? NSSize(width: 4, height: 1) : NSSize(width: 1, height: 2)
        let image = NSImage(size: size, flipped: false) { rect in
            gap.setFill()
            rect.fill()
            line.setFill()
            NSRect(x: 0, y: 0, width: vertical ? 1 : rect.width, height: vertical ? rect.height : 1).fill()
            return true
        }
        return NSColor(patternImage: image)
    }

    /// Top-to-bottom gradient as a pattern colour exactly `height` tall (tiles sideways).
    static func gelPattern(_ stops: [NSColor], height: CGFloat) -> NSColor {
        let h = max(1, height.rounded())
        let image = NSImage(size: NSSize(width: 1, height: h), flipped: true) { rect in
            NSGradient(colors: stops)?.draw(in: rect, angle: 90)
            return true
        }
        return NSColor(patternImage: image)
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
    private let ribsLayer = CALayer()
    private let topLineLayer = CALayer()
    private static let topLineHeight: CGFloat = 3

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer = gradientLayer
        // Layer y grows upwards on macOS: start at the top edge, end at the bottom.
        gradientLayer.startPoint = CGPoint(x: 0.5, y: 1)
        gradientLayer.endPoint = CGPoint(x: 0.5, y: 0)
        ribsLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        ribsLayer.frame = gradientLayer.bounds
        gradientLayer.addSublayer(ribsLayer)
        topLineLayer.isHidden = true
        gradientLayer.addSublayer(topLineLayer)
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func apply(_ gradient: (top: NSColor, bottom: NSColor)?, ribs: NSColor? = nil, topLine: NSColor? = nil) {
        guard let gradient = gradient else {
            isHidden = true
            return
        }
        gradientLayer.colors = [gradient.top.cgColor, gradient.bottom.cgColor]
        ribsLayer.frame = gradientLayer.bounds
        ribsLayer.backgroundColor = ribs?.cgColor
        topLineLayer.backgroundColor = topLine?.cgColor
        topLineLayer.isHidden = topLine == nil
        layoutTopLine()
        isHidden = false
    }

    override func layout() {
        super.layout()
        ribsLayer.frame = gradientLayer.bounds
        layoutTopLine()
    }

    private func layoutTopLine() {
        topLineLayer.frame = CGRect(
            x: 0,
            y: gradientLayer.bounds.height - Self.topLineHeight,
            width: gradientLayer.bounds.width,
            height: Self.topLineHeight
        )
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
