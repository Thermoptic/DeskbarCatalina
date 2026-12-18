import AppKit
import CoreGraphics
import Darwin
import Foundation

enum SMAgentActivityState: String, Codable, Equatable {
    case working
    case thinking
    case idle
    case waitingPermission = "waiting_permission"
    case waitingInput = "waiting_input"
    case stopped

    init(rawValue: String) {
        switch rawValue {
        case Self.working.rawValue:
            self = .working
        case Self.thinking.rawValue:
            self = .thinking
        case Self.waitingPermission.rawValue:
            self = .waitingPermission
        case Self.waitingInput.rawValue:
            self = .waitingInput
        case Self.stopped.rawValue:
            self = .stopped
        default:
            self = .idle
        }
    }

    var badgeLabel: String {
        switch self {
        case .working:
            return "work"
        case .thinking:
            return "think"
        case .idle:
            return "idle"
        case .waitingPermission:
            return "perm"
        case .waitingInput:
            return "input"
        case .stopped:
            return "stop"
        }
    }

    var displayName: String {
        switch self {
        case .working:
            return "Working"
        case .thinking:
            return "Thinking"
        case .idle:
            return "Idle"
        case .waitingPermission:
            return "Waiting for permission"
        case .waitingInput:
            return "Waiting for input"
        case .stopped:
            return "Stopped"
        }
    }

    var color: NSColor {
        switch self {
        case .working:
            return .systemGreen
        case .thinking:
            return .systemBlue
        case .idle:
            return .secondaryLabelColor
        case .waitingPermission:
            return .systemOrange
        case .waitingInput:
            return .systemPurple
        case .stopped:
            return .systemRed
        }
    }
}

struct SMAgentWindowAnnotation: Equatable {
    let sessionID: String
    let friendlyName: String
    let workingDirectory: String
    let node: String?
    let provider: String
    let sessionStatus: String
    let activityState: SMAgentActivityState
    let currentTask: String?
    let agentStatusText: String?
    let lastToolName: String?
    let lastActionSummary: String?
    let tokensUsed: Int?
    let tmuxSession: String
    let terminalWindowID: CGWindowID
    let terminalTTY: String
    let terminalFrame: CGRect?
    let isSelectedTerminalTab: Bool
    /// Pending results this agent owes the user, or nil when it is not an idle
    /// agent with tracked obligations. Independent of `activityState`.
    let waiting: SMAgentWaitingState?

    var isLocalTerminalBacked: Bool {
        terminalWindowID != 0 && !terminalTTY.isEmpty
    }

    func with(waiting: SMAgentWaitingState?) -> SMAgentWindowAnnotation {
        SMAgentWindowAnnotation(
            sessionID: sessionID,
            friendlyName: friendlyName,
            workingDirectory: workingDirectory,
            node: node,
            provider: provider,
            sessionStatus: sessionStatus,
            activityState: activityState,
            currentTask: currentTask,
            agentStatusText: agentStatusText,
            lastToolName: lastToolName,
            lastActionSummary: lastActionSummary,
            tokensUsed: tokensUsed,
            tmuxSession: tmuxSession,
            terminalWindowID: terminalWindowID,
            terminalTTY: terminalTTY,
            terminalFrame: terminalFrame,
            isSelectedTerminalTab: isSelectedTerminalTab,
            waiting: waiting
        )
    }
}

struct SMWatchSummary: Equatable {
    let workingCount: Int
    let thinkingCount: Int
    let waitingPermissionCount: Int
    let waitingInputCount: Int
    let idleCount: Int
    let stoppedCount: Int
    let totalCount: Int

    static let empty = SMWatchSummary(
        workingCount: 0,
        thinkingCount: 0,
        waitingPermissionCount: 0,
        waitingInputCount: 0,
        idleCount: 0,
        stoppedCount: 0,
        totalCount: 0
    )

    init(sessions: [SMSessionSnapshot]) {
        var workingCount = 0
        var thinkingCount = 0
        var waitingPermissionCount = 0
        var waitingInputCount = 0
        var idleCount = 0
        var stoppedCount = 0

        for session in sessions {
            switch session.activityState {
            case .working:
                workingCount += 1
            case .thinking:
                thinkingCount += 1
            case .waitingPermission:
                waitingPermissionCount += 1
            case .waitingInput:
                waitingInputCount += 1
            case .idle:
                idleCount += 1
            case .stopped:
                stoppedCount += 1
            }
        }

        self.workingCount = workingCount
        self.thinkingCount = thinkingCount
        self.waitingPermissionCount = waitingPermissionCount
        self.waitingInputCount = waitingInputCount
        self.idleCount = idleCount
        self.stoppedCount = stoppedCount
        totalCount = sessions.count
    }

    private init(
        workingCount: Int,
        thinkingCount: Int,
        waitingPermissionCount: Int,
        waitingInputCount: Int,
        idleCount: Int,
        stoppedCount: Int,
        totalCount: Int
    ) {
        self.workingCount = workingCount
        self.thinkingCount = thinkingCount
        self.waitingPermissionCount = waitingPermissionCount
        self.waitingInputCount = waitingInputCount
        self.idleCount = idleCount
        self.stoppedCount = stoppedCount
        self.totalCount = totalCount
    }

    var waitingCount: Int {
        waitingPermissionCount + waitingInputCount
    }

    var activeCount: Int {
        workingCount + waitingCount
    }

    var inactiveCount: Int {
        idleCount + stoppedCount
    }

    var aggregateState: SMAgentActivityState {
        if workingCount > 0 {
            return .working
        }
        if thinkingCount > 0 {
            return .thinking
        }
        if waitingPermissionCount > 0 {
            return .waitingPermission
        }
        if waitingInputCount > 0 {
            return .waitingInput
        }
        if stoppedCount > 0, totalCount == stoppedCount {
            return .stopped
        }
        return .idle
    }
}

struct SMWatchWindowAnnotation: Equatable {
    let terminalWindowID: CGWindowID
    let terminalTTY: String
    let terminalFrame: CGRect?
    let isSelectedTerminalTab: Bool
    let summary: SMWatchSummary

    var aggregateState: SMAgentActivityState {
        summary.aggregateState
    }
}

struct SMSessionSnapshot: Equatable {
    let id: String
    let friendlyName: String?
    let workingDirectory: String
    let node: String?
    let provider: String
    let status: String
    let activityState: SMAgentActivityState
    let currentTask: String?
    let agentStatusText: String?
    let lastToolName: String?
    let lastActionSummary: String?
    let tokensUsed: Int?
    let tmuxSession: String
    let tmuxSocketName: String?
    let waiting: SMAgentWaitingState?

    var displayName: String {
        let trimmedName = friendlyName?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmedName = trimmedName, !trimmedName.isEmpty {
            return trimmedName
        }

        return id
    }
}

struct SMTmuxClientSnapshot: Equatable {
    let tty: String
    let tmuxSession: String
}

struct SMTerminalTabSnapshot: Equatable {
    let windowID: CGWindowID
    let tty: String
    let frame: CGRect?
    let isSelected: Bool
}

struct SMAgentAnnotationMergeResult {
    let annotations: [SMAgentWindowAnnotation]
    let lastObservedAtBySessionID: [String: Date]
}

enum SMPluginAgentMenuAction {
    case copySessionID
    case rename
    case openTerminalLikeThis
    case retire
    case retireAndClose
}

final class SMPluginAgentMenuCommand: NSObject {
    let action: SMPluginAgentMenuAction
    let annotation: SMAgentWindowAnnotation
    weak var presentationView: NSView?

    init(action: SMPluginAgentMenuAction, annotation: SMAgentWindowAnnotation) {
        self.action = action
        self.annotation = annotation
    }
}

enum SMPluginAgentMenuFactory {
    static func makeMenu(
        annotation: SMAgentWindowAnnotation,
        target: AnyObject?,
        action: Selector
    ) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        menu.addItem(metadataItem(annotation.friendlyName))
        menu.addItem(metadataItem("\(annotation.activityState.displayName) - \(annotation.provider) - \(annotation.sessionStatus)"))
        if let waiting = annotation.waiting {
            waiting.detailLines.forEach { menu.addItem(metadataItem($0)) }
        }
        if let node = trimmed(annotation.node), node != "primary" {
            menu.addItem(metadataItem("Node: \(node)"))
        }
        if let agentStatusText = trimmed(annotation.agentStatusText) {
            menu.addItem(metadataItem(agentStatusText))
        } else if let currentTask = trimmed(annotation.currentTask) {
            menu.addItem(metadataItem(currentTask))
        }
        if let lastActionSummary = trimmed(annotation.lastActionSummary) {
            menu.addItem(metadataItem("Last: \(lastActionSummary)"))
        } else if let lastToolName = trimmed(annotation.lastToolName) {
            menu.addItem(metadataItem("Tool: \(lastToolName)"))
        }
        if let tokensUsed = annotation.tokensUsed, tokensUsed > 0 {
            menu.addItem(metadataItem("Tokens: \(tokensUsed)"))
        }
        menu.addItem(metadataItem("Dir: \(abbreviatedPath(annotation.workingDirectory))"))
        menu.addItem(.separator())
        menu.addItem(item("Copy SM ID", .copySessionID, annotation, target, action))
        menu.addItem(item("Rename", .rename, annotation, target, action))
        if annotation.isLocalTerminalBacked {
            menu.addItem(item("New Terminal Like This", .openTerminalLikeThis, annotation, target, action))
        }
        menu.addItem(.separator())
        menu.addItem(item("Retire", .retire, annotation, target, action))
        if annotation.isLocalTerminalBacked {
            menu.addItem(item("Retire and Close", .retireAndClose, annotation, target, action))
        }
        return menu
    }

    private static func metadataItem(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    private static func item(
        _ title: String,
        _ menuAction: SMPluginAgentMenuAction,
        _ annotation: SMAgentWindowAnnotation,
        _ target: AnyObject?,
        _ action: Selector
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = target
        item.representedObject = SMPluginAgentMenuCommand(action: menuAction, annotation: annotation)
        return item
    }

    private static func trimmed(_ value: String?) -> String? {
        let trimmedValueRaw = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let trimmedValue = trimmedValueRaw, !trimmedValue.isEmpty else {
            return nil
        }

        return trimmedValue
    }

    private static func abbreviatedPath(_ path: String) -> String {
        let homeDirectory = NSHomeDirectory()
        guard path == homeDirectory || path.hasPrefix("\(homeDirectory)/") else {
            return path
        }

        return "~" + path.dropFirst(homeDirectory.count)
    }
}

/// WinDock (Catalina) build: the Session Manager plugin talked to the original
/// author's private `sm` agent server. It is not part of WinDock, so this stub
/// keeps the API surface the taskbar views compile against and never publishes
/// any data. `AppDelegate` no longer creates an instance.
final class SMPluginService: ObservableObject {
    static let terminalBundleIdentifier = "com.apple.Terminal"

    @Published private(set) var windowAnnotations: [CGWindowID: SMAgentWindowAnnotation] = [:]
    @Published private(set) var agentTabs: [SMAgentWindowAnnotation] = []
    @Published private(set) var watchSummary: SMWatchSummary = .empty
    @Published private(set) var watchWindows: [SMWatchWindowAnnotation] = []
    @Published private(set) var terminalTabCountByWindowID: [CGWindowID: Int] = [:]

    init(pollInterval: TimeInterval = 2.0, isEnabled: Bool = true) {}

    func setEnabled(_ isEnabled: Bool) {}
    func refresh(forceTerminalMapping: Bool = false) {}
    func openOrActivateWatch() {}
    func openNewWatchWindow() {}
    func activate(annotation: SMAgentWindowAnnotation) {}
    func openTerminalLike(annotation: SMAgentWindowAnnotation, inWorkingDirectory: Bool) {}
    func rename(annotation: SMAgentWindowAnnotation, presentationView: NSView?) {}
    func retire(annotation: SMAgentWindowAnnotation, closeTerminal: Bool) {}
}
