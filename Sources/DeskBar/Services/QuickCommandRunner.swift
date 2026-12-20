import AppKit

/// WinDock: runs a Quick Command. Shell commands run in zsh as a login shell (so PATH is
/// the one you know from Terminal); the result comes back as a small note, or as a window if
/// "show the output" is on for that command.
final class QuickCommandRunner {
    static let shared = QuickCommandRunner()

    private final class OutputBuffer {
        private let lock = NSLock()
        private var data = Data()

        func append(_ chunk: Data) {
            lock.lock()
            data.append(chunk)
            lock.unlock()
        }

        var text: String {
            lock.lock()
            let copy = data
            lock.unlock()
            return String(data: copy, encoding: .utf8) ?? ""
        }
    }

    func run(_ command: QuickCommand, anchor: NSView) {
        if command.confirm && !confirmRun(command) {
            return
        }
        switch command.kind {
        case .app:
            openTarget(command.target, anchor: anchor)
        case .url:
            openURL(command.target, anchor: anchor)
        case .shell:
            runShell(command, anchor: anchor)
        case .appleScript:
            runAppleScript(command, anchor: anchor)
        case .pasteText:
            pasteText(command.target)
        }
    }

    // MARK: Asking first

    private func confirmRun(_ command: QuickCommand) -> Bool {
        let alert = NSAlert()
        alert.messageText = "Run \"\(command.name)\"?"
        let preview = command.target.count > 500 ? String(command.target.prefix(500)) + "…" : command.target
        alert.informativeText = preview
        alert.alertStyle = .informational
        alert.addButton(withTitle: "Run")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal() == .alertFirstButtonReturn
    }

    // MARK: Open

    private func openTarget(_ target: String, anchor: NSView) {
        let trimmed = target.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            NSSound.beep()
            return
        }
        if !trimmed.contains("/") && !trimmed.hasPrefix("~") && trimmed.contains(".") {
            TaskbarClickActions.openApplication(bundleIdentifier: trimmed)
            return
        }
        let path = (trimmed as NSString).expandingTildeInPath
        guard FileManager.default.fileExists(atPath: path) else {
            CaptureToast.shared.show(image: nil, text: "Not found: \(trimmed)", anchor: anchor)
            return
        }
        NSWorkspace.shared.open(URL(fileURLWithPath: path))
    }

    private func openURL(_ target: String, anchor: NSView) {
        var text = target.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            NSSound.beep()
            return
        }
        if !text.contains("://") && !text.hasPrefix("mailto:") && !text.hasPrefix("tel:") {
            text = "https://" + text
        }
        guard let url = URL(string: text) else {
            CaptureToast.shared.show(image: nil, text: "Not a valid web address", anchor: anchor)
            return
        }
        NSWorkspace.shared.open(url)
    }

    // MARK: Shell

    private func runShell(_ command: QuickCommand, anchor: NSView) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-lc", command.target]
        process.standardInput = FileHandle.nullDevice
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        let buffer = OutputBuffer()
        pipe.fileHandleForReading.readabilityHandler = { handle in
            let chunk = handle.availableData
            if chunk.isEmpty {
                handle.readabilityHandler = nil
            } else {
                buffer.append(chunk)
            }
        }
        process.terminationHandler = { [weak self] finished in
            let status = finished.terminationStatus
            // Let the last chunk arrive, then stop listening so a command that left a
            // background process behind cannot keep us waiting.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                pipe.fileHandleForReading.readabilityHandler = nil
                self?.finish(command, status: status, output: buffer.text, anchor: anchor)
            }
        }
        do {
            try process.run()
        } catch {
            pipe.fileHandleForReading.readabilityHandler = nil
            CaptureToast.shared.show(image: nil, text: "Could not start \"\(command.name)\"", anchor: anchor)
        }
    }

    private func finish(_ command: QuickCommand, status: Int32, output: String, anchor: NSView) {
        let trimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
        if command.showOutput && !trimmed.isEmpty {
            showOutputWindow(title: command.name, text: trimmed, status: status)
            return
        }
        let firstLine = trimmed.components(separatedBy: "\n").first ?? ""
        let shortLine = firstLine.count > 70 ? String(firstLine.prefix(70)) + "…" : firstLine
        var message: String
        if status == 0 {
            message = shortLine.isEmpty ? "\(command.name): done" : shortLine
        } else {
            message = "\(command.name) failed (code \(status))"
            if !shortLine.isEmpty {
                message += ": " + shortLine
            }
        }
        CaptureToast.shared.show(image: nil, text: message, anchor: anchor)
    }

    private func showOutputWindow(title: String, text: String, status: Int32) {
        let alert = NSAlert()
        alert.messageText = status == 0 ? title : "\(title) (code \(status))"
        alert.alertStyle = status == 0 ? .informational : .warning
        let textView = NSTextView(frame: NSRect(x: 0, y: 0, width: 520, height: 220))
        textView.string = text
        textView.isEditable = false
        textView.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 520, height: 220))
        scroll.documentView = textView
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        alert.accessoryView = scroll
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Copy")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertSecondButtonReturn {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
        }
    }

    // MARK: AppleScript

    private func runAppleScript(_ command: QuickCommand, anchor: NSView) {
        var errorInfo: NSDictionary?
        let script = NSAppleScript(source: command.target)
        let result = script?.executeAndReturnError(&errorInfo)
        if let errorInfo = errorInfo {
            let message = errorInfo["NSAppleScriptErrorMessage"] as? String ?? "The script failed"
            if command.showOutput {
                showOutputWindow(title: command.name, text: message, status: 1)
            } else {
                CaptureToast.shared.show(image: nil, text: "\(command.name): \(message)", anchor: anchor)
            }
            return
        }
        let text = result?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if command.showOutput && !text.isEmpty {
            showOutputWindow(title: command.name, text: text, status: 0)
        } else {
            CaptureToast.shared.show(image: nil, text: text.isEmpty ? "\(command.name): done" : text, anchor: anchor)
        }
    }

    // MARK: Paste text

    private func pasteText(_ template: String) {
        let text = Self.expand(template)
        let pasteboard = NSPasteboard.general
        let previous = pasteboard.string(forType: .string)
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            Self.postCommandV()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                if let previous = previous {
                    pasteboard.clearContents()
                    pasteboard.setString(previous, forType: .string)
                }
            }
        }
    }

    private static func expand(_ template: String) -> String {
        let now = Date()
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "HH:mm"
        let date = dateFormatter.string(from: now)
        let time = timeFormatter.string(from: now)
        var text = template.replacingOccurrences(of: "{datetime}", with: date + " " + time)
        text = text.replacingOccurrences(of: "{date}", with: date)
        text = text.replacingOccurrences(of: "{time}", with: time)
        return text
    }

    private static func postCommandV() {
        let source = CGEventSource(stateID: .combinedSessionState)
        let keyV: CGKeyCode = 9
        let down = CGEvent(keyboardEventSource: source, virtualKey: keyV, keyDown: true)
        down?.flags = .maskCommand
        down?.post(tap: .cghidEventTap)
        let up = CGEvent(keyboardEventSource: source, virtualKey: keyV, keyDown: false)
        up?.flags = .maskCommand
        up?.post(tap: .cghidEventTap)
    }
}
