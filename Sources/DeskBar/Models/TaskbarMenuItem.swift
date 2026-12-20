import Foundation

/// WinDock: one entry of the taskbar menu (the menu you get when you right-click a free
/// spot on the taskbar). The "Settings…" entry is required; the others are the user's own.
struct TaskbarMenuItem: Equatable {
    static let settingsID = "settings"

    let id: String
    var name: String
    var action: TaskbarClickAction

    init(id: String = UUID().uuidString, name: String, action: TaskbarClickAction) {
        self.id = id
        self.name = name
        self.action = action
    }

    /// The Settings entry cannot be removed or renamed, but it can be moved.
    var isRequired: Bool {
        id == TaskbarMenuItem.settingsID
    }

    static var settings: TaskbarMenuItem {
        TaskbarMenuItem(id: settingsID, name: "Settings…", action: .openSettings)
    }

    static var defaultItems: [TaskbarMenuItem] {
        [settings]
    }

    /// Stored as plain strings so the setting travels with Export / Import.
    var dictionary: [String: String] {
        ["id": id, "name": name, "action": action.rawValue]
    }

    /// Reads the stored list and makes sure the Settings entry is there.
    static func load(from stored: [[String: String]]?) -> [TaskbarMenuItem] {
        var items: [TaskbarMenuItem] = []
        for entry in stored ?? [] {
            guard let id = entry["id"],
                  let name = entry["name"],
                  let rawAction = entry["action"],
                  let action = TaskbarClickAction(rawValue: rawAction) else {
                continue
            }
            items.append(TaskbarMenuItem(id: id, name: name, action: action))
        }
        if let index = items.firstIndex(where: { $0.isRequired }) {
            items[index] = .settings
        } else {
            items.insert(.settings, at: 0)
        }
        return items
    }
}
