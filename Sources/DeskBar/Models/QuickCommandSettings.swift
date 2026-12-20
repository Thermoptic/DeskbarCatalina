import Foundation
import Combine

/// WinDock: Quick Commands, small buttons you make yourself (Settings > Widgets > Quick commands).

enum QuickCommandKind: String, CaseIterable, Codable {
    case app
    case url
    case shell
    case appleScript
    case pasteText

    var title: String {
        switch self {
        case .app: return "Open an app, file or folder"
        case .url: return "Open a web address"
        case .shell: return "Run a shell command"
        case .appleScript: return "Run an AppleScript"
        case .pasteText: return "Paste a piece of text"
        }
    }

    var shortTitle: String {
        switch self {
        case .app: return "Open"
        case .url: return "Web address"
        case .shell: return "Shell command"
        case .appleScript: return "AppleScript"
        case .pasteText: return "Paste text"
        }
    }

    var hint: String {
        switch self {
        case .app:
            return "The path of an app, file or folder, for example /Applications/Calculator.app or ~/Downloads. A bundle ID such as com.apple.Terminal also works."
        case .url:
            return "For example https://github.com. Without https:// it is added for you. mailto: links work too."
        case .shell:
            return "Runs in zsh like a Terminal window, with your usual PATH. The result is shown in a small note. If you start something in the background with &, add >/dev/null 2>&1 before the &."
        case .appleScript:
            return "A full AppleScript, for example: tell application \"Finder\" to empty the trash. The first time, macOS may ask for permission to control the app."
        case .pasteText:
            return "The text is pasted into the app you are in. {date}, {time} and {datetime} are replaced by now. Your clipboard is put back afterwards."
        }
    }

    /// Kinds that run code and therefore ask first by default.
    var runsCode: Bool {
        self == .shell || self == .appleScript
    }
}

struct QuickCommand: Codable, Equatable {
    var id: UUID
    var name: String
    var icon: String
    var kind: QuickCommandKind
    var target: String
    var confirm: Bool
    var showOutput: Bool

    init(
        id: UUID = UUID(),
        name: String,
        icon: String,
        kind: QuickCommandKind,
        target: String,
        confirm: Bool? = nil,
        showOutput: Bool = false
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.kind = kind
        self.target = target
        self.confirm = confirm ?? kind.runsCode
        self.showOutput = showOutput
    }
}

final class QuickCommandSettings: ObservableObject {
    static let shared = QuickCommandSettings()

    /// The bar shows at most this many command buttons; the rest are in the right-click menu.
    static let visibleLimit = 12

    private let defaults = UserDefaults.standard

    @Published var showWidget: Bool {
        didSet { defaults.set(showWidget, forKey: "windockQuickCommandsShow") }
    }
    @Published var collapsed: Bool {
        didSet { defaults.set(collapsed, forKey: "windockQuickCommandsCollapsed") }
    }
    /// Fold the widget in again after a command was run.
    @Published var collapseAfterUse: Bool {
        didSet { defaults.set(collapseAfterUse, forKey: "windockQuickCommandsCollapseAfterUse") }
    }
    @Published var showNames: Bool {
        didSet { defaults.set(showNames, forKey: "windockQuickCommandsShowNames") }
    }
    @Published var commands: [QuickCommand] {
        didSet {
            if let data = try? JSONEncoder().encode(commands) {
                defaults.set(data, forKey: "windockQuickCommands")
            }
        }
    }

    private init() {
        let stored = UserDefaults.standard
        showWidget = stored.object(forKey: "windockQuickCommandsShow") as? Bool ?? true
        collapsed = stored.object(forKey: "windockQuickCommandsCollapsed") as? Bool ?? true
        showNames = stored.object(forKey: "windockQuickCommandsShowNames") as? Bool ?? false
        collapseAfterUse = stored.object(forKey: "windockQuickCommandsCollapseAfterUse") as? Bool ?? false
        if let data = stored.data(forKey: "windockQuickCommands"),
           let decoded = try? JSONDecoder().decode([QuickCommand].self, from: data) {
            commands = decoded
        } else {
            commands = []
        }
    }

    func upsert(_ command: QuickCommand) {
        if let index = commands.firstIndex(where: { $0.id == command.id }) {
            commands[index] = command
        } else {
            commands.append(command)
        }
    }

    func remove(_ command: QuickCommand) {
        commands.removeAll { $0.id == command.id }
    }

    func move(_ command: QuickCommand, by offset: Int) {
        guard let index = commands.firstIndex(where: { $0.id == command.id }) else {
            return
        }
        let target = index + offset
        guard commands.indices.contains(target) else {
            return
        }
        commands.swapAt(index, target)
    }
}

/// Ready-made commands to start from (Settings > Widgets > Quick commands > Add example).
enum QuickCommandPresets {
    static var all: [QuickCommand] {
        let appPath = Bundle.main.bundlePath
        let restartDeskBar = "(sleep 1; open '\(appPath)') >/dev/null 2>&1 & pkill -x DeskBar"
        let hiddenFiles = "if [ \"$(defaults read com.apple.finder AppleShowAllFiles 2>/dev/null)\" = \"1\" ]; then defaults write com.apple.finder AppleShowAllFiles -bool false; else defaults write com.apple.finder AppleShowAllFiles -bool true; fi; killall Finder"
        return [
            QuickCommand(name: "Restart Finder", icon: "refresh", kind: .shell, target: "killall Finder", confirm: false),
            QuickCommand(name: "Restart Dock", icon: "refresh", kind: .shell, target: "killall Dock", confirm: false),
            QuickCommand(name: "Restart DeskBar", icon: "power", kind: .shell, target: restartDeskBar, confirm: false),
            QuickCommand(name: "Empty Trash", icon: "trash", kind: .appleScript, target: "tell application \"Finder\" to empty the trash", confirm: true),
            QuickCommand(name: "Toggle Dark Mode", icon: "moon", kind: .appleScript, target: "tell application \"System Events\" to tell appearance preferences to set dark mode to not dark mode", confirm: false),
            QuickCommand(name: "Eject All Disks", icon: "drive", kind: .appleScript, target: "tell application \"Finder\" to eject (every disk whose ejectable is true)", confirm: true),
            QuickCommand(name: "Screen Saver", icon: "eye", kind: .shell, target: "open -a ScreenSaverEngine", confirm: false),
            QuickCommand(name: "Stay Awake 1 h", icon: "coffee", kind: .shell, target: "caffeinate -d -t 3600 >/dev/null 2>&1 &", confirm: false),
            QuickCommand(name: "Copy Public IP", icon: "globe", kind: .shell, target: "curl -s https://ifconfig.me | pbcopy; pbpaste", confirm: false),
            QuickCommand(name: "Show Hidden Files", icon: "eye", kind: .shell, target: hiddenFiles, confirm: true),
            QuickCommand(name: "Paste Today's Date", icon: "calendar", kind: .pasteText, target: "{date}", confirm: false),
            QuickCommand(name: "Downloads", icon: "download", kind: .app, target: "~/Downloads", confirm: false)
        ]
    }
}
