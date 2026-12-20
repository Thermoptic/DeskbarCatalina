import AppKit

/// WinDock: hides or shows the icons on the desktop, like "Hide desktop icons" on Windows.
/// Finder draws them, so the hidden Finder setting `CreateDesktop` is switched and Finder
/// restarted. The files stay in ~/Desktop. The state is kept by macOS, so it survives
/// restarts of DeskBar and of the Mac until it is toggled back.
enum DesktopIcons {
    private static let queue = DispatchQueue(label: "windock.desktopicons")

    /// True unless the setting has been switched off.
    static var iconsAreShown: Bool {
        let value = CFPreferencesCopyAppValue("CreateDesktop" as CFString, "com.apple.finder" as CFString)
        if let number = value as? NSNumber {
            return number.boolValue
        }
        if let text = value as? String {
            return !(text == "0" || text.lowercased() == "false" || text.lowercased() == "no")
        }
        return true
    }

    static func toggle() {
        setShown(!iconsAreShown)
    }

    static func setShown(_ shown: Bool) {
        queue.async {
            run("/usr/bin/defaults", ["write", "com.apple.finder", "CreateDesktop", "-bool", shown ? "true" : "false"])
            run("/usr/bin/killall", ["Finder"])
        }
    }

    private static func run(_ path: String, _ arguments: [String]) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            NSSound.beep()
        }
    }
}
