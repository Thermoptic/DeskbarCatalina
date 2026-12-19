import AppKit

/// WinDock: how a Quick Folder opens when its launcher icon is clicked.
enum QuickFolderDisplay: String, Codable, CaseIterable {
    /// A menu with the folder's contents; subfolders open as submenus.
    case list
    /// A grid of large icons, like a Dock stack.
    case stack
    /// Opens the folder in Finder.
    case folder

    var title: String {
        switch self {
        case .list: return "List"
        case .stack: return "Stack"
        case .folder: return "Folder (open in Finder)"
        }
    }
}

/// WinDock: a folder pinned to the launcher (Settings > Launcher > Quick Folders).
struct QuickFolder: Codable, Equatable {
    var id: String
    var name: String
    var path: String
    /// "system" = the folder's own icon, "custom" = `customIconPath`, otherwise a colour id
    /// from `QuickFolderIcons.colorStyles`.
    var iconStyle: String
    var customIconPath: String?
    var display: QuickFolderDisplay

    var url: URL {
        URL(fileURLWithPath: path)
    }

    static func new(path: String) -> QuickFolder {
        QuickFolder(
            id: UUID().uuidString,
            name: (path as NSString).lastPathComponent,
            path: path,
            iconStyle: "blue",
            customIconPath: nil,
            display: .list
        )
    }
}

/// Icons for Quick Folders: coloured folders, the folder's own icon, or a custom image.
enum QuickFolderIcons {
    struct ColorStyle {
        let id: String
        let title: String
        let color: NSColor
    }

    static let colorStyles: [ColorStyle] = [
        ColorStyle(id: "blue", title: "Blue", color: NSColor(calibratedRed: 0.25, green: 0.55, blue: 0.95, alpha: 1)),
        ColorStyle(id: "green", title: "Green", color: NSColor(calibratedRed: 0.30, green: 0.72, blue: 0.35, alpha: 1)),
        ColorStyle(id: "red", title: "Red", color: NSColor(calibratedRed: 0.90, green: 0.25, blue: 0.25, alpha: 1)),
        ColorStyle(id: "orange", title: "Orange", color: NSColor(calibratedRed: 0.98, green: 0.55, blue: 0.15, alpha: 1)),
        ColorStyle(id: "yellow", title: "Yellow", color: NSColor(calibratedRed: 0.98, green: 0.80, blue: 0.10, alpha: 1)),
        ColorStyle(id: "purple", title: "Purple", color: NSColor(calibratedRed: 0.58, green: 0.35, blue: 0.85, alpha: 1)),
        ColorStyle(id: "pink", title: "Pink", color: NSColor(calibratedRed: 0.95, green: 0.40, blue: 0.65, alpha: 1)),
        ColorStyle(id: "graphite", title: "Graphite", color: NSColor(calibratedRed: 0.45, green: 0.48, blue: 0.52, alpha: 1))
    ]

    static func image(for folder: QuickFolder) -> NSImage {
        switch folder.iconStyle {
        case "custom":
            if let path = folder.customIconPath, let image = NSImage(contentsOfFile: path) {
                return image
            }
            return NSWorkspace.shared.icon(forFile: folder.path)
        case "system":
            return NSWorkspace.shared.icon(forFile: folder.path)
        default:
            if let style = colorStyles.first(where: { $0.id == folder.iconStyle }) {
                return tintedFolder(style.color)
            }
            return NSWorkspace.shared.icon(forFile: folder.path)
        }
    }

    /// The system folder icon recoloured: keeps its shading, takes the colour's hue.
    static func tintedFolder(_ color: NSColor, size: CGFloat = 64) -> NSImage {
        let base = NSImage(named: NSImage.folderName) ?? NSWorkspace.shared.icon(forFile: NSHomeDirectory())
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            base.draw(in: rect)
            color.setFill()
            rect.fill(using: .color)
            base.draw(in: rect, from: .zero, operation: .destinationIn, fraction: 1)
            return true
        }
        return image
    }
}
