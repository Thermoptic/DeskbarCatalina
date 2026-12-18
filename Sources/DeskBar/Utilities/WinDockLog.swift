import Foundation

/// Temporary diagnostics for the Catalina port. Prints timestamped lines to
/// stderr (visible when DeskBar is started from Terminal) and to Console.app.
enum WinDockLog {
    static var isEnabled = true

    private static let start = Date()

    static func log(_ message: @autoclosure () -> String) {
        guard isEnabled else {
            return
        }
        let elapsed = Date().timeIntervalSince(start)
        let thread = Thread.isMainThread ? "main" : "bg"
        let line = String(format: "[WinDock %8.3f %@] ", elapsed, thread) + message()
        FileHandle.standardError.write((line + "\n").data(using: .utf8)!)
    }

    /// Runs `work` and logs how long it took when it exceeds `threshold` seconds.
    @discardableResult
    static func timed<T>(_ label: String, threshold: TimeInterval = 0.05, _ work: () -> T) -> T {
        let begin = Date()
        let result = work()
        let duration = Date().timeIntervalSince(begin)
        if duration >= threshold {
            log(String(format: "SLOW %@: %.3f s", label, duration))
        }
        return result
    }
}
