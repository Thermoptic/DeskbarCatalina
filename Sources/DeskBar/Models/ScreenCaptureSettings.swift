import Foundation
import Combine

/// WinDock: settings for the Screen Capture widget (Settings > Widgets > Screen capture).
/// Kept apart from TaskbarSettings; every value lives in UserDefaults under "windockCapture…".

enum CaptureSaveMode: String, CaseIterable {
    case fileAndClipboard
    case clipboardOnly
    case fileOnly

    var title: String {
        switch self {
        case .fileAndClipboard: return "Save a file and copy to the clipboard"
        case .clipboardOnly: return "Copy to the clipboard only"
        case .fileOnly: return "Save a file only"
        }
    }
}

enum CaptureImageFormat: String, CaseIterable {
    case png
    case jpg

    var title: String {
        switch self {
        case .png: return "PNG (sharp, larger files)"
        case .jpg: return "JPEG (smaller files)"
        }
    }
}

enum CaptureColorFormat: String, CaseIterable {
    case hex
    case rgb

    var title: String {
        switch self {
        case .hex: return "HEX  (#1A2B3C)"
        case .rgb: return "RGB  (rgb(26, 43, 60))"
        }
    }
}

final class ScreenCaptureSettings: ObservableObject {
    static let shared = ScreenCaptureSettings()

    static let delayChoices = [0, 3, 5, 10]
    static let recentCountChoices = [6, 9, 12, 20]

    private let defaults = UserDefaults.standard

    @Published var showWidget: Bool {
        didSet { defaults.set(showWidget, forKey: "windockCaptureShowWidget") }
    }
    @Published var collapsed: Bool {
        didSet { defaults.set(collapsed, forKey: "windockCaptureCollapsed") }
    }
    /// Fold the widget in again after one of its buttons was used.
    @Published var collapseAfterUse: Bool {
        didSet { defaults.set(collapseAfterUse, forKey: "windockCaptureCollapseAfterUse") }
    }

    // Which buttons the expanded widget shows.
    @Published var showSelection: Bool {
        didSet { defaults.set(showSelection, forKey: "windockCaptureShowSelection") }
    }
    @Published var showWindow: Bool {
        didSet { defaults.set(showWindow, forKey: "windockCaptureShowWindow") }
    }
    @Published var showScreen: Bool {
        didSet { defaults.set(showScreen, forKey: "windockCaptureShowScreen") }
    }
    @Published var showRecord: Bool {
        didSet { defaults.set(showRecord, forKey: "windockCaptureShowRecord") }
    }
    @Published var showText: Bool {
        didSet { defaults.set(showText, forKey: "windockCaptureShowText") }
    }
    @Published var showColor: Bool {
        didSet { defaults.set(showColor, forKey: "windockCaptureShowColor") }
    }
    @Published var showRecents: Bool {
        didSet { defaults.set(showRecents, forKey: "windockCaptureShowRecents") }
    }

    // Capturing.
    @Published var delay: Int {
        didSet { defaults.set(delay, forKey: "windockCaptureDelay") }
    }
    @Published var saveMode: CaptureSaveMode {
        didSet { defaults.set(saveMode.rawValue, forKey: "windockCaptureSaveMode") }
    }
    /// Empty = the folder macOS itself uses for screenshots.
    @Published var folderPath: String {
        didSet { defaults.set(folderPath, forKey: "windockCaptureFolderPath") }
    }
    @Published var format: CaptureImageFormat {
        didSet { defaults.set(format.rawValue, forKey: "windockCaptureFormat") }
    }
    @Published var includeCursor: Bool {
        didSet { defaults.set(includeCursor, forKey: "windockCaptureIncludeCursor") }
    }
    @Published var windowShadow: Bool {
        didSet { defaults.set(windowShadow, forKey: "windockCaptureWindowShadow") }
    }
    @Published var playSound: Bool {
        didSet { defaults.set(playSound, forKey: "windockCapturePlaySound") }
    }
    @Published var showToast: Bool {
        didSet { defaults.set(showToast, forKey: "windockCaptureShowToast") }
    }
    @Published var openAfterCapture: Bool {
        didSet { defaults.set(openAfterCapture, forKey: "windockCaptureOpenAfter") }
    }
    @Published var recordAudio: Bool {
        didSet { defaults.set(recordAudio, forKey: "windockCaptureRecordAudio") }
    }

    // Recent captures box.
    @Published var recentCount: Int {
        didSet { defaults.set(recentCount, forKey: "windockCaptureRecentCount") }
    }
    @Published var recentsIncludeRecordings: Bool {
        didSet { defaults.set(recentsIncludeRecordings, forKey: "windockCaptureRecentsRecordings") }
    }
    @Published var recentsCloseAfterCopy: Bool {
        didSet { defaults.set(recentsCloseAfterCopy, forKey: "windockCaptureRecentsClose") }
    }

    // Colors.
    @Published var colorFormat: CaptureColorFormat {
        didSet { defaults.set(colorFormat.rawValue, forKey: "windockCaptureColorFormat") }
    }
    @Published var recentColors: [String] {
        didSet { defaults.set(recentColors, forKey: "windockCaptureRecentColors") }
    }

    private static func bool(_ key: String, _ fallback: Bool) -> Bool {
        UserDefaults.standard.object(forKey: key) as? Bool ?? fallback
    }

    private static func int(_ key: String, _ fallback: Int) -> Int {
        UserDefaults.standard.object(forKey: key) as? Int ?? fallback
    }

    private init() {
        let stored = UserDefaults.standard
        showWidget = Self.bool("windockCaptureShowWidget", true)
        collapsed = Self.bool("windockCaptureCollapsed", true)
        collapseAfterUse = Self.bool("windockCaptureCollapseAfterUse", false)
        showSelection = Self.bool("windockCaptureShowSelection", true)
        showWindow = Self.bool("windockCaptureShowWindow", true)
        showScreen = Self.bool("windockCaptureShowScreen", true)
        showRecord = Self.bool("windockCaptureShowRecord", true)
        showText = Self.bool("windockCaptureShowText", true)
        showColor = Self.bool("windockCaptureShowColor", true)
        showRecents = Self.bool("windockCaptureShowRecents", true)
        delay = Self.int("windockCaptureDelay", 0)
        saveMode = CaptureSaveMode(rawValue: stored.string(forKey: "windockCaptureSaveMode") ?? "") ?? .fileAndClipboard
        folderPath = stored.string(forKey: "windockCaptureFolderPath") ?? ""
        format = CaptureImageFormat(rawValue: stored.string(forKey: "windockCaptureFormat") ?? "") ?? .png
        includeCursor = Self.bool("windockCaptureIncludeCursor", false)
        windowShadow = Self.bool("windockCaptureWindowShadow", true)
        playSound = Self.bool("windockCapturePlaySound", true)
        showToast = Self.bool("windockCaptureShowToast", true)
        openAfterCapture = Self.bool("windockCaptureOpenAfter", false)
        recordAudio = Self.bool("windockCaptureRecordAudio", false)
        recentCount = Self.int("windockCaptureRecentCount", 9)
        recentsIncludeRecordings = Self.bool("windockCaptureRecentsRecordings", true)
        recentsCloseAfterCopy = Self.bool("windockCaptureRecentsClose", true)
        colorFormat = CaptureColorFormat(rawValue: stored.string(forKey: "windockCaptureColorFormat") ?? "") ?? .hex
        recentColors = stored.stringArray(forKey: "windockCaptureRecentColors") ?? []
    }

    // MARK: Derived

    var hasEnabledButton: Bool {
        showSelection || showWindow || showScreen || showRecord || showText || showColor || showRecents
    }

    /// The folder new captures go to: the custom one if it exists, else macOS' own.
    var captureFolder: URL {
        let custom = folderPath.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty {
            let expanded = (custom as NSString).expandingTildeInPath
            if Self.directoryExists(expanded) {
                return URL(fileURLWithPath: expanded, isDirectory: true)
            }
        }
        return Self.systemScreenshotFolder()
    }

    var usesSystemFolder: Bool {
        folderPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Where DeskBar keeps captures that are copied to the clipboard only, so they can
    /// still appear in the recent list.
    var historyFolder: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let folder = support.appendingPathComponent("DeskBar", isDirectory: true)
            .appendingPathComponent("CaptureHistory", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: nil)
        return folder
    }

    static func systemScreenshotFolder() -> URL {
        if let location = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location") {
            let expanded = (location as NSString).expandingTildeInPath
            if directoryExists(expanded) {
                return URL(fileURLWithPath: expanded, isDirectory: true)
            }
        }
        if let desktop = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first {
            return desktop
        }
        return URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
    }

    private static func directoryExists(_ path: String) -> Bool {
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory)
        return exists && isDirectory.boolValue
    }

    func addRecentColor(_ text: String) {
        var colors = recentColors.filter { $0 != text }
        colors.insert(text, at: 0)
        recentColors = Array(colors.prefix(8))
    }
}
