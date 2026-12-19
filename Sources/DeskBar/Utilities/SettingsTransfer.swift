import AppKit

/// WinDock: export all DeskBar settings (theme, layout, shortcuts, pinned apps, Quick Folders,
/// tray and widget options…) to a .plist file, and import such a file on another Mac.
/// Import writes the values to the app's defaults and relaunches DeskBar so every view
/// picks them up.
enum SettingsTransfer {
    static let fileExtension = "deskbarsettings"
    private static let formatKey = "DeskBarSettingsFormat"
    private static let versionKey = "DeskBarVersion"

    /// Machine-specific keys that should not travel to another Mac.
    private static func isPortable(_ key: String) -> Bool {
        if key == formatKey || key == versionKey {
            return false
        }
        let excludedPrefixes = ["NS", "Apple", "com.apple", "SU", "WebKit"]
        if excludedPrefixes.contains(where: { key.hasPrefix($0) }) {
            return false
        }
        // Display IDs differ between Macs, and login items must be registered on each Mac.
        let excludedKeys: Set<String> = [
            "systemResourceWidgetPinnedDisplayID",
            "sessionManagerWidgetPinnedDisplayID",
            "startAtLogin"
        ]
        return !excludedKeys.contains(key)
    }

    private static var domainName: String {
        Bundle.main.bundleIdentifier ?? "com.deskbar.app"
    }

    // MARK: Export

    static func export(from window: NSWindow?) {
        let panel = NSSavePanel()
        panel.title = "Export DeskBar Settings"
        panel.prompt = "Export"
        panel.allowedFileTypes = [fileExtension]
        panel.isExtensionHidden = false
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        panel.nameFieldStringValue = "DeskBar Settings \(formatter.string(from: Date())).\(fileExtension)"
        panel.directoryURL = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first

        let handler: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .OK, let url = panel.url else {
                return
            }
            do {
                try write(to: url)
            } catch {
                showError("The settings could not be exported.", error: error, window: window)
            }
        }
        if let window = window {
            panel.beginSheetModal(for: window, completionHandler: handler)
        } else {
            handler(panel.runModal())
        }
    }

    private static func write(to url: URL) throws {
        UserDefaults.standard.synchronize()
        let domain = UserDefaults.standard.persistentDomain(forName: domainName) ?? [:]
        var values: [String: Any] = [:]
        for (key, value) in domain where isPortable(key) {
            values[key] = value
        }
        values[formatKey] = 1
        values[versionKey] = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let data = try PropertyListSerialization.data(fromPropertyList: values, format: .xml, options: 0)
        try data.write(to: url, options: .atomic)
    }

    // MARK: Import

    static func importSettings(from window: NSWindow?) {
        let panel = NSOpenPanel()
        panel.title = "Import DeskBar Settings"
        panel.prompt = "Import"
        panel.allowedFileTypes = [fileExtension, "plist"]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false

        let handler: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .OK, let url = panel.url else {
                return
            }
            // Let the open panel's sheet finish closing before showing the confirmation.
            DispatchQueue.main.async {
                confirmAndImport(url, window: window)
            }
        }
        if let window = window {
            panel.beginSheetModal(for: window, completionHandler: handler)
        } else {
            handler(panel.runModal())
        }
    }

    private static func confirmAndImport(_ url: URL, window: NSWindow?) {
        let values: [String: Any]
        do {
            let data = try Data(contentsOf: url)
            let plist = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
            guard let dictionary = plist as? [String: Any], dictionary[formatKey] != nil else {
                showError("This file is not a DeskBar settings file.", error: nil, window: window)
                return
            }
            values = dictionary
        } catch {
            showError("The settings file could not be read.", error: error, window: window)
            return
        }

        let alert = NSAlert()
        alert.messageText = "Import these settings?"
        let version = values[versionKey] as? String ?? "?"
        alert.informativeText = "Your current DeskBar settings will be replaced with the ones in “\(url.lastPathComponent)” (exported from DeskBar \(version)). DeskBar restarts to apply them."
        alert.addButton(withTitle: "Import and Restart")
        alert.addButton(withTitle: "Cancel")
        let onResponse: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .alertFirstButtonReturn else {
                return
            }
            apply(values)
            relaunch()
        }
        if let window = window {
            alert.beginSheetModal(for: window, completionHandler: onResponse)
        } else {
            onResponse(alert.runModal())
        }
    }

    private static func apply(_ values: [String: Any]) {
        let defaults = UserDefaults.standard
        let current = defaults.persistentDomain(forName: domainName) ?? [:]
        // Replace: portable keys missing from the file go back to their defaults.
        for key in current.keys where isPortable(key) && values[key] == nil {
            defaults.removeObject(forKey: key)
        }
        for (key, value) in values where isPortable(key) {
            defaults.set(value, forKey: key)
        }
        defaults.synchronize()
    }

    /// Starts a fresh copy of DeskBar a moment after this one quits.
    private static func relaunch() {
        let path = Bundle.main.bundlePath
        let task = Process()
        task.launchPath = "/bin/sh"
        task.arguments = ["-c", "sleep 1; /usr/bin/open \"$0\"", path]
        do {
            try task.run()
        } catch {
            NSLog("DeskBar: relaunch failed: \(error)")
        }
        NSApp.terminate(nil)
    }

    private static func showError(_ message: String, error: Error?, window: NSWindow?) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = message
        alert.informativeText = error?.localizedDescription ?? ""
        if let window = window {
            alert.beginSheetModal(for: window, completionHandler: nil)
        } else {
            alert.runModal()
        }
    }
}
