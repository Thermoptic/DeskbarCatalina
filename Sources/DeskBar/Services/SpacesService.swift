import AppKit
import ApplicationServices
import Combine

/// WinDock: settings of the Desktops widget (Settings > Widgets > Desktops).
final class SpacesWidgetSettings: ObservableObject {
    static let shared = SpacesWidgetSettings()

    private let defaults = UserDefaults.standard

    @Published var showWidget: Bool {
        didSet { defaults.set(showWidget, forKey: "windockSpacesShow") }
    }
    @Published var collapsed: Bool {
        didSet { defaults.set(collapsed, forKey: "windockSpacesCollapsed") }
    }
    /// Fold the widget in again after switching desktop.
    @Published var collapseAfterUse: Bool {
        didSet { defaults.set(collapseAfterUse, forKey: "windockSpacesCollapseAfterUse") }
    }

    private init() {
        let stored = UserDefaults.standard
        showWidget = stored.object(forKey: "windockSpacesShow") as? Bool ?? true
        collapsed = stored.object(forKey: "windockSpacesCollapsed") as? Bool ?? true
        collapseAfterUse = stored.object(forKey: "windockSpacesCollapseAfterUse") as? Bool ?? false
    }
}

/// One normal desktop (full screen apps have their own spaces and are not listed).
struct DesktopSpace: Equatable {
    let id: UInt64
    /// Position among ALL spaces of the display, full screen ones included: Ctrl+arrow steps
    /// through those too.
    let position: Int
    /// "App — window title" for every window on this desktop.
    let windows: [String]
}

struct DesktopSpacesSnapshot: Equatable {
    var spaces: [DesktopSpace] = []
    var currentID: UInt64 = 0
    var currentPosition: Int = 0
}

/// WinDock: reads the desktops (Spaces) of a display and the windows on each. macOS has no
/// public API for this, so the private window server functions are looked up with dlsym; if
/// they are missing the list is simply empty.
final class SpacesService {
    static let shared = SpacesService()

    private typealias MainConnectionFunc = @convention(c) () -> Int32
    private typealias DisplaySpacesFunc = @convention(c) (Int32) -> Unmanaged<CFArray>?
    private typealias SpaceWindowsFunc = @convention(c) (
        Int32, UInt32, CFArray, UInt32, UnsafeMutablePointer<UInt64>, UnsafeMutablePointer<UInt64>
    ) -> Unmanaged<CFArray>?

    private let mainConnection: MainConnectionFunc?
    private let displaySpaces: DisplaySpacesFunc?
    private let spaceWindows: SpaceWindowsFunc?

    private init() {
        let defaultHandle = UnsafeMutableRawPointer(bitPattern: -2)
        if let symbol = dlsym(defaultHandle, "CGSMainConnectionID") {
            mainConnection = unsafeBitCast(symbol, to: MainConnectionFunc.self)
        } else {
            mainConnection = nil
        }
        if let symbol = dlsym(defaultHandle, "CGSCopyManagedDisplaySpaces") {
            displaySpaces = unsafeBitCast(symbol, to: DisplaySpacesFunc.self)
        } else {
            displaySpaces = nil
        }
        if let symbol = dlsym(defaultHandle, "CGSCopyWindowsWithOptionsAndTags") {
            spaceWindows = unsafeBitCast(symbol, to: SpaceWindowsFunc.self)
        } else {
            spaceWindows = nil
        }
    }

    func snapshot(displayID: CGDirectDisplayID) -> DesktopSpacesSnapshot {
        var result = DesktopSpacesSnapshot()
        guard let mainConnection = mainConnection,
              let displaySpaces = displaySpaces else {
            return result
        }
        let connection = mainConnection()
        guard let displays = displaySpaces(connection)?.takeRetainedValue() as? [[String: Any]] else {
            return result
        }

        // With "Displays have separate Spaces" off there is one entry, called "Main".
        var uuidString: String?
        if let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue() {
            uuidString = CFUUIDCreateString(nil, uuid) as String?
        }
        let display = displays.first { ($0["Display Identifier"] as? String) == uuidString } ?? displays.first
        guard let spaces = display?["Spaces"] as? [[String: Any]] else {
            return result
        }
        let current = display?["Current Space"] as? [String: Any]
        result.currentID = spaceID(current)

        let windowNames = currentWindowNames()
        for (position, space) in spaces.enumerated() {
            let id = spaceID(space)
            if id == result.currentID {
                result.currentPosition = position
            }
            // Type 0 is a normal desktop.
            if (space["type"] as? NSNumber)?.intValue ?? 0 != 0 {
                continue
            }
            let windows = windowIDs(on: id, connection: connection).compactMap { windowNames[$0] }
            result.spaces.append(DesktopSpace(id: id, position: position, windows: windows))
        }
        return result
    }

    private func spaceID(_ space: [String: Any]?) -> UInt64 {
        let number = (space?["ManagedSpaceID"] as? NSNumber) ?? (space?["id64"] as? NSNumber)
        return number?.uint64Value ?? 0
    }

    private func windowIDs(on space: UInt64, connection: Int32) -> [CGWindowID] {
        guard let spaceWindows = spaceWindows else {
            return []
        }
        var setTags: UInt64 = 0
        var clearTags: UInt64 = 0
        let spaces = [NSNumber(value: space)] as CFArray
        // Option 2: the windows that are on screen on that space (not minimized or hidden).
        guard let list = spaceWindows(connection, 0, spaces, 2, &setTags, &clearTags)?.takeRetainedValue() as? [NSNumber] else {
            return []
        }
        return list.map { $0.uint32Value }
    }

    /// The real app windows, by window number. Titles need the Screen Recording permission;
    /// without it only the app name is shown.
    private func currentWindowNames() -> [CGWindowID: String] {
        guard let list = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return [:]
        }
        var regularApps: [pid_t: String] = [:]
        let ownPID = ProcessInfo.processInfo.processIdentifier
        for application in NSWorkspace.shared.runningApplications where application.activationPolicy == .regular {
            if application.processIdentifier != ownPID {
                regularApps[application.processIdentifier] = application.localizedName ?? "App"
            }
        }

        var names: [CGWindowID: String] = [:]
        for info in list {
            guard let number = info[kCGWindowNumber as String] as? NSNumber,
                  let pid = info[kCGWindowOwnerPID as String] as? NSNumber,
                  let appName = regularApps[pid.int32Value],
                  (info[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
                  ((info[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1) > 0,
                  let bounds = info[kCGWindowBounds as String] as? [String: Any],
                  ((bounds["Width"] as? NSNumber)?.doubleValue ?? 0) >= 80,
                  ((bounds["Height"] as? NSNumber)?.doubleValue ?? 0) >= 60 else {
                continue
            }
            let title = info[kCGWindowName as String] as? String ?? ""
            names[number.uint32Value] = title.isEmpty ? appName : "\(appName) — \(title)"
        }
        return names
    }

    /// Switches desktop the way you would by hand: Ctrl+left/right, once per step.
    func step(by offset: Int) {
        guard offset != 0 else {
            return
        }
        let keyCode: CGKeyCode = offset > 0 ? 124 : 123
        for index in 0..<abs(offset) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25 * Double(index)) {
                let source = CGEventSource(stateID: .hidSystemState)
                for keyDown in [true, false] {
                    let event = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: keyDown)
                    // Arrow keys carry these two flags; without them the system shortcut
                    // is not recognised.
                    event?.flags = [.maskControl, .maskSecondaryFn, .maskNumericPad]
                    event?.post(tap: .cghidEventTap)
                }
            }
        }
    }
}
