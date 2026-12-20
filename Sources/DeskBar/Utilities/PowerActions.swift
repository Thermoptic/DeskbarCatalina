import AppKit

/// WinDock: Log out, Sleep, Restart and Shut down, for the shortcuts and the taskbar menu.
/// Log out, Restart and Shut down ask first, because they can lose unsaved work.
enum PowerActions {
    static func perform(_ action: TaskbarClickAction) {
        switch action {
        case .sleep:
            run("/usr/bin/pmset", ["sleepnow"])
        case .logOut:
            confirm(
                title: "Log out now?",
                detail: "Your apps will be asked to quit. Unsaved work may be lost.",
                button: "Log Out"
            ) {
                runScript("tell application \"loginwindow\" to «event aevtrlgo»")
            }
        case .restart:
            confirm(
                title: "Restart now?",
                detail: "Your apps will be asked to quit. Unsaved work may be lost.",
                button: "Restart"
            ) {
                runScript("tell application \"loginwindow\" to «event aevtrrst»")
            }
        case .shutDown:
            confirm(
                title: "Shut down now?",
                detail: "Your apps will be asked to quit. Unsaved work may be lost.",
                button: "Shut Down"
            ) {
                runScript("tell application \"loginwindow\" to «event aevtrsdn»")
            }
        default:
            break
        }
    }

    private static func confirm(title: String, detail: String, button: String, then work: () -> Void) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = detail
        alert.addButton(withTitle: button)
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            work()
        }
    }

    private static func runScript(_ source: String) {
        run("/usr/bin/osascript", ["-e", source])
    }

    private static func run(_ path: String, _ arguments: [String]) {
        DispatchQueue.global(qos: .userInitiated).async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: path)
            process.arguments = arguments
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            do {
                try process.run()
                process.waitUntilExit()
            } catch {
                DispatchQueue.main.async {
                    NSSound.beep()
                }
            }
        }
    }
}
