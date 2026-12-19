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

/// WinDock: a plain folder, or a smart folder that shows Spotlight search results.
enum QuickFolderKind: String, Codable, CaseIterable {
    case folder
    case smart

    var title: String {
        switch self {
        case .folder: return "Folder"
        case .smart: return "Smart Folder"
        }
    }
}

/// WinDock: sort order inside a Quick Folder.
enum QuickFolderSort: String, Codable, CaseIterable {
    case name
    case dateModified
    case dateAdded
    case dateCreated
    case kind

    var title: String {
        switch self {
        case .name: return "Name"
        case .dateModified: return "Date Modified (newest first)"
        case .dateAdded: return "Date Added (newest first)"
        case .dateCreated: return "Date Created (newest first)"
        case .kind: return "Kind"
        }
    }
}

/// WinDock: which files a smart folder looks for.
enum SmartFileKind: String, Codable, CaseIterable {
    case any, documents, pdf, images, movies, music, archives, applications

    var title: String {
        switch self {
        case .any: return "Any file"
        case .documents: return "Documents"
        case .pdf: return "PDF files"
        case .images: return "Images"
        case .movies: return "Movies"
        case .music: return "Music"
        case .archives: return "Archives (zip, dmg…)"
        case .applications: return "Applications"
        }
    }

    /// Uniform type identifiers matched against kMDItemContentTypeTree (any of them).
    var contentTypes: [String] {
        switch self {
        case .any: return []
        case .documents:
            return ["public.text", "public.composite-content", "com.adobe.pdf",
                    "public.presentation", "public.spreadsheet"]
        case .pdf: return ["com.adobe.pdf"]
        case .images: return ["public.image"]
        case .movies: return ["public.movie"]
        case .music: return ["public.audio"]
        case .archives: return ["public.archive", "com.apple.disk-image"]
        case .applications: return ["com.apple.application-bundle"]
        }
    }
}

/// WinDock: how recently a smart folder's files must have changed.
enum SmartFileAge: String, Codable, CaseIterable {
    case any, today, week, month, year

    var title: String {
        switch self {
        case .any: return "Any time"
        case .today: return "Today"
        case .week: return "The last 7 days"
        case .month: return "The last 30 days"
        case .year: return "The last year"
        }
    }

    var cutoff: Date? {
        let calendar = Calendar.current
        let now = Date()
        switch self {
        case .any: return nil
        case .today: return calendar.startOfDay(for: now)
        case .week: return calendar.date(byAdding: .day, value: -7, to: now)
        case .month: return calendar.date(byAdding: .day, value: -30, to: now)
        case .year: return calendar.date(byAdding: .year, value: -1, to: now)
        }
    }
}

/// WinDock: a smart folder's search, run with Spotlight inside the Quick Folder's path.
struct SmartFolderCriteria: Codable, Equatable {
    var fileKind: SmartFileKind = .any
    var changedWithin: SmartFileAge = .week
    var nameContains: String = ""
}

/// WinDock: a folder pinned to the launcher (Settings > Launcher > Quick Folders).
struct QuickFolder: Codable, Equatable {
    var id: String
    var name: String
    /// The folder, or for a smart folder the place it searches in.
    var path: String
    /// "system" = the folder's own icon, "custom" = `customIconPath`, otherwise a colour id
    /// from `QuickFolderIcons.colorStyles`.
    var iconStyle: String
    var customIconPath: String?
    var display: QuickFolderDisplay
    var kind: QuickFolderKind = .folder
    var sortOrder: QuickFolderSort = .name
    var foldersFirst: Bool = true
    /// Red badge with the number of items added since the folder was last opened.
    var showBadge: Bool = false
    var lastOpened: Date?
    var smart: SmartFolderCriteria = SmartFolderCriteria()

    var url: URL {
        URL(fileURLWithPath: path)
    }

    init(
        id: String,
        name: String,
        path: String,
        iconStyle: String,
        customIconPath: String?,
        display: QuickFolderDisplay
    ) {
        self.id = id
        self.name = name
        self.path = path
        self.iconStyle = iconStyle
        self.customIconPath = customIconPath
        self.display = display
    }

    // Folders saved by an earlier version lack the newer keys: fill in the defaults.
    private enum CodingKeys: String, CodingKey {
        case id, name, path, iconStyle, customIconPath, display
        case kind, sortOrder, foldersFirst, showBadge, lastOpened, smart
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        path = try container.decode(String.self, forKey: .path)
        iconStyle = try container.decodeIfPresent(String.self, forKey: .iconStyle) ?? "blue"
        customIconPath = try container.decodeIfPresent(String.self, forKey: .customIconPath)
        display = try container.decodeIfPresent(QuickFolderDisplay.self, forKey: .display) ?? .list
        kind = try container.decodeIfPresent(QuickFolderKind.self, forKey: .kind) ?? .folder
        sortOrder = try container.decodeIfPresent(QuickFolderSort.self, forKey: .sortOrder) ?? .name
        foldersFirst = try container.decodeIfPresent(Bool.self, forKey: .foldersFirst) ?? true
        showBadge = try container.decodeIfPresent(Bool.self, forKey: .showBadge) ?? false
        lastOpened = try container.decodeIfPresent(Date.self, forKey: .lastOpened)
        smart = try container.decodeIfPresent(SmartFolderCriteria.self, forKey: .smart) ?? SmartFolderCriteria()
    }
}

/// WinDock: sorting and "new since" helpers for Quick Folder contents.
enum QuickFolderSorter {
    static let resourceKeys: [URLResourceKey] = [
        .isDirectoryKey, .isPackageKey, .contentModificationDateKey,
        .addedToDirectoryDateKey, .creationDateKey, .localizedTypeDescriptionKey
    ]

    static func sort(_ urls: [URL], by order: QuickFolderSort, foldersFirst: Bool) -> [URL] {
        let keys = Set(resourceKeys)
        let entries = urls.map { url -> (url: URL, values: URLResourceValues?) in
            (url, try? url.resourceValues(forKeys: keys))
        }
        let sorted = entries.sorted { lhs, rhs in
            if foldersFirst {
                let leftFolder = isFolder(lhs.values)
                let rightFolder = isFolder(rhs.values)
                if leftFolder != rightFolder {
                    return leftFolder
                }
            }
            switch order {
            case .name:
                return byName(lhs.url, rhs.url)
            case .dateModified:
                return newer(lhs.values?.contentModificationDate, rhs.values?.contentModificationDate, lhs.url, rhs.url)
            case .dateAdded:
                return newer(lhs.values?.addedToDirectoryDate ?? lhs.values?.creationDate,
                             rhs.values?.addedToDirectoryDate ?? rhs.values?.creationDate, lhs.url, rhs.url)
            case .dateCreated:
                return newer(lhs.values?.creationDate, rhs.values?.creationDate, lhs.url, rhs.url)
            case .kind:
                let leftKind = lhs.values?.localizedTypeDescription ?? ""
                let rightKind = rhs.values?.localizedTypeDescription ?? ""
                if leftKind != rightKind {
                    return leftKind.localizedStandardCompare(rightKind) == .orderedAscending
                }
                return byName(lhs.url, rhs.url)
            }
        }
        return sorted.map { $0.url }
    }

    /// Items added (or created) after `date`.
    static func countNewer(_ urls: [URL], than date: Date) -> Int {
        let keys: Set<URLResourceKey> = [.addedToDirectoryDateKey, .creationDateKey]
        return urls.filter { url in
            let values = try? url.resourceValues(forKeys: keys)
            guard let added = values?.addedToDirectoryDate ?? values?.creationDate else {
                return false
            }
            return added > date
        }.count
    }

    private static func isFolder(_ values: URLResourceValues?) -> Bool {
        values?.isDirectory == true && values?.isPackage != true
    }

    private static func byName(_ lhs: URL, _ rhs: URL) -> Bool {
        lhs.lastPathComponent.localizedStandardCompare(rhs.lastPathComponent) == .orderedAscending
    }

    private static func newer(_ lhs: Date?, _ rhs: Date?, _ lhsURL: URL, _ rhsURL: URL) -> Bool {
        let left = lhs ?? .distantPast
        let right = rhs ?? .distantPast
        if left != right {
            return left > right
        }
        return byName(lhsURL, rhsURL)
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
                return tintedFolder(style.color, smart: folder.kind == .smart)
            }
            return NSWorkspace.shared.icon(forFile: folder.path)
        }
    }

    /// The system folder icon recoloured: keeps its shading, takes the colour's hue.
    /// A smart folder gets a small gear-like dot pattern so it reads as "smart".
    static func tintedFolder(_ color: NSColor, size: CGFloat = 64, smart: Bool = false) -> NSImage {
        let base = NSImage(named: NSImage.folderName) ?? NSWorkspace.shared.icon(forFile: NSHomeDirectory())
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            base.draw(in: rect)
            color.setFill()
            rect.fill(using: .color)
            base.draw(in: rect, from: .zero, operation: .destinationIn, fraction: 1)
            if smart {
                // Magnifier on the folder front.
                let side = rect.width * 0.34
                let lens = NSRect(x: rect.midX - side * 0.55, y: rect.minY + rect.height * 0.24, width: side * 0.8, height: side * 0.8)
                let ring = NSBezierPath(ovalIn: lens)
                ring.lineWidth = max(1.5, rect.width * 0.05)
                NSColor(white: 1, alpha: 0.9).setStroke()
                ring.stroke()
                let handle = NSBezierPath()
                handle.move(to: NSPoint(x: lens.maxX - lens.width * 0.12, y: lens.minY + lens.height * 0.12))
                handle.line(to: NSPoint(x: lens.maxX + side * 0.28, y: lens.minY - side * 0.28))
                handle.lineWidth = max(2, rect.width * 0.07)
                handle.lineCapStyle = .round
                handle.stroke()
            }
            return true
        }
        return image
    }
}
