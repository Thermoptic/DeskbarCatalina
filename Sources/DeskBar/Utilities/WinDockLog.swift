import Foundation

/// Diagnostics for the Catalina port: timestamped lines on stderr, visible when
/// DeskBar is started from Terminal. Off unless WINDOCK_DEBUG=1 is set:
///   WINDOCK_DEBUG=1 ./.build/release/DeskBar.app/Contents/MacOS/DeskBar 2>&1 | tee windock.log
enum WinDockLog {
    static var isEnabled = ProcessInfo.processInfo.environment["WINDOCK_DEBUG"] == "1"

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
