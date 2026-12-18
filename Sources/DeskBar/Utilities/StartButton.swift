import AppKit

/// WinDock: icon and action of the Start button (leftmost taskbar button).
enum StartButton {
    // MARK: Names shown in Settings and menus

    static func title(for icon: StartButtonIcon) -> String {
        switch icon {
        case .launchpad: return "Launchpad icon"
        case .fourSquares: return "Four squares"
        case .dotGrid: return "Dot grid"
        case .appleLogo: return "Apple logo"
        case .custom: return "Custom image…"
        }
    }

    static func title(for action: StartButtonAction) -> String {
        switch action {
        case .launchpad: return "Launchpad"
        case .applicationsMenu: return "Applications menu"
        case .applicationsFolder: return "Applications folder"
        case .spotlight: return "Spotlight search"
        case .missionControl: return "Mission Control"
        case .showDesktop: return "Show desktop"
        case .homeFolder: return "Home folder"
        case .systemPreferences: return "System Preferences"
        }
    }

    // MARK: Icon

    static let iconSize = NSSize(width: 28, height: 28)

    static func icon(for settings: TaskbarSettings) -> NSImage? {
        switch settings.startButtonIcon {
        case .launchpad:
            return AppsLauncher.icon()
        case .fourSquares:
            return fourSquaresIcon()
        case .dotGrid:
            return dotGridIcon()
        case .appleLogo:
            return appleLogoIcon()
        case .custom:
            if let path = settings.startButtonCustomIconPath,
               let image = NSImage(contentsOfFile: path) {
                return image
            }
            return AppsLauncher.icon()
        }
    }

    /// Template image: tinted to match the theme's text colour.
    private static func fourSquaresIcon() -> NSImage {
        drawnTemplate { rect in
            let gap: CGFloat = 2
            let inset: CGFloat = 5
            let side = (rect.width - inset * 2 - gap) / 2
            for row in 0..<2 {
                for column in 0..<2 {
                    let square = NSRect(
                        x: rect.minX + inset + CGFloat(column) * (side + gap),
                        y: rect.minY + inset + CGFloat(row) * (side + gap),
                        width: side,
                        height: side
                    )
                    NSBezierPath(roundedRect: square, xRadius: 1.5, yRadius: 1.5).fill()
                }
            }
        }
    }

    private static func dotGridIcon() -> NSImage {
        drawnTemplate { rect in
            let dot: CGFloat = 4
            let spacing: CGFloat = 4
            let total = dot * 3 + spacing * 2
            let origin = NSPoint(x: rect.midX - total / 2, y: rect.midY - total / 2)
            for row in 0..<3 {
                for column in 0..<3 {
                    let circle = NSRect(
                        x: origin.x + CGFloat(column) * (dot + spacing),
                        y: origin.y + CGFloat(row) * (dot + spacing),
                        width: dot,
                        height: dot
                    )
                    NSBezierPath(ovalIn: circle).fill()
                }
            }
        }
    }

    /// The Apple logo glyph (U+F8FF) from the system font, as a template image.
    static func appleLogoIcon() -> NSImage {
        drawnTemplate { rect in
            let font = NSFont.systemFont(ofSize: rect.height * 0.8)
            let glyph = NSAttributedString(
                string: "\u{F8FF}",
                attributes: [.font: font, .foregroundColor: NSColor.black]
            )
            let size = glyph.size()
            glyph.draw(at: NSPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2))
        }
    }

    static func drawnTemplate(_ draw: @escaping (NSRect) -> Void) -> NSImage {
        let image = NSImage(size: iconSize, flipped: false) { rect in
            NSColor.black.setFill()
            draw(rect)
            return true
        }
        image.isTemplate = true
        return image
    }

    // MARK: Actions

    static func perform(_ action: StartButtonAction, from view: NSView) {
        switch action {
        case .launchpad:
            AppsLauncher.open()
        case .applicationsMenu:
            showApplicationsMenu(from: view)
        case .applicationsFolder:
            NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications", isDirectory: true))
        case .spotlight:
            postSpotlightShortcut()
        case .missionControl:
            openApplication(bundleIdentifier: "com.apple.exposelauncher", arguments: [])
        case .showDesktop:
            // Mission Control.app with argument "1" shows the desktop.
            openApplication(bundleIdentifier: "com.apple.exposelauncher", arguments: ["1"])
        case .homeFolder:
            NSWorkspace.shared.open(FileManager.default.homeDirectoryForCurrentUser)
        case .systemPreferences:
            openApplication(bundleIdentifier: "com.apple.systempreferences", arguments: [])
        }
    }

    private static func openApplication(bundleIdentifier: String, arguments: [String]) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) else {
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.arguments = arguments
        configuration.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: configuration)
    }

    /// Presses Command-Space, the default Spotlight shortcut. Uses the Accessibility
    /// permission DeskBar already has.
    private static func postSpotlightShortcut() {
        let spaceKeyCode: CGKeyCode = 49
        let source = CGEventSource(stateID: .hidSystemState)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: spaceKeyCode, keyDown: true)
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: spaceKeyCode, keyDown: false)
        keyDown?.flags = .maskCommand
        keyUp?.flags = .maskCommand
        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)
    }

    // MARK: Applications menu

    private static func showApplicationsMenu(from view: NSView) {
        let menu = NSMenu(title: "Applications")
        menu.autoenablesItems = false

        for application in installedApplications() {
            let item = NSMenuItem(
                title: application.name,
                action: #selector(StartMenuTarget.openApplication(_:)),
                keyEquivalent: ""
            )
            item.target = StartMenuTarget.shared
            item.representedObject = application.url
            let icon = NSWorkspace.shared.icon(forFile: application.url.path)
            icon.size = NSSize(width: 16, height: 16)
            item.image = icon
            menu.addItem(item)
        }

        menu.addItem(.separator())
        let folderItem = NSMenuItem(
            title: "Open Applications Folder",
            action: #selector(StartMenuTarget.openApplicationsFolder(_:)),
            keyEquivalent: ""
        )
        folderItem.target = StartMenuTarget.shared
        menu.addItem(folderItem)

        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: view.bounds.maxY + 4), in: view)
    }

    private struct InstalledApplication {
        let name: String
        let url: URL
    }

    private static func installedApplications() -> [InstalledApplication] {
        let fileManager = FileManager.default
        let folders = [
            "/Applications",
            "/Applications/Utilities",
            "/System/Applications",
            "/System/Applications/Utilities",
            fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Applications").path
        ]

        var seenPaths = Set<String>()
        var applications: [InstalledApplication] = []
        for folder in folders {
            guard let names = try? fileManager.contentsOfDirectory(atPath: folder) else {
                continue
            }
            for name in names where name.hasSuffix(".app") {
                let url = URL(fileURLWithPath: folder).appendingPathComponent(name)
                guard seenPaths.insert(url.resolvingSymlinksInPath().path).inserted else {
                    continue
                }
                let displayName = (fileManager.displayName(atPath: url.path) as NSString).deletingPathExtension
                applications.append(InstalledApplication(name: displayName, url: url))
            }
        }

        return applications.sorted {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }
}

/// Target object for the Applications menu items (NSMenuItem holds its target weakly).
final class StartMenuTarget: NSObject {
    static let shared = StartMenuTarget()

    @objc
    func openApplication(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else {
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: configuration)
    }

    @objc
    func openApplicationsFolder(_ sender: Any?) {
        NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications", isDirectory: true))
    }
}
