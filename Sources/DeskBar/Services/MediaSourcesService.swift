import AppKit

/// WinDock: the players shown in the sound panel.
///
/// macOS only reports one "now playing" app at a time, so Spotify and Music are asked
/// directly (AppleScript, run with osascript off the main thread). Anything else, such as
/// YouTube in a browser, comes from the system's now-playing service.
struct MediaSource {
    enum Kind: Equatable {
        case spotify
        case music
        case system
    }

    var kind: Kind
    var title: String
    var detail: String
    var duration: Double = 0
    var elapsed: Double = 0
    var isPlaying = false
    var artwork: NSImage?
    var artworkURL: URL?
    /// False when macOS has not allowed DeskBar to control the app.
    var isControllable = true

    var progress: CGFloat {
        duration > 0 ? CGFloat(min(1, max(0, elapsed / duration))) : 0
    }
}

final class MediaSourcesService {
    private static let players: [(kind: MediaSource.Kind, bundleID: String, name: String)] = [
        (.spotify, "com.spotify.client", "Spotify"),
        (.music, "com.apple.Music", "Music")
    ]

    var didChange: (() -> Void)?
    private(set) var sources: [MediaSource] = []

    private let queue = DispatchQueue(label: "com.deskbar.mediasources")
    private var artworkCache: [URL: NSImage] = [:]
    private var isRefreshing = false

    func refresh() {
        guard !isRefreshing else {
            return
        }
        isRefreshing = true

        let running = Self.players.filter {
            !NSRunningApplication.runningApplications(withBundleIdentifier: $0.bundleID).isEmpty
        }
        queue.async { [weak self] in
            var found: [MediaSource] = []
            for player in running {
                if let source = Self.query(kind: player.kind, bundleID: player.bundleID, name: player.name) {
                    found.append(source)
                }
            }
            DispatchQueue.main.async {
                self?.addSystemSource(to: found)
            }
        }
    }

    func send(_ command: NowPlayingService.Command, to source: MediaSource) {
        guard let player = Self.players.first(where: { $0.kind == source.kind }) else {
            NowPlayingService.shared.send(command)
            refreshSoon()
            return
        }
        let verb: String
        switch command {
        case .previous: verb = "previous track"
        case .togglePlayPause: verb = "playpause"
        case .next: verb = "next track"
        }
        queue.async {
            _ = Self.run("tell application id \"\(player.bundleID)\" to \(verb)")
        }
        refreshSoon()
    }

    private func refreshSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            self?.refresh()
        }
    }

    private func addSystemSource(to players: [MediaSource]) {
        NowPlayingService.shared.fetchDetails { [weak self] details in
            guard let self = self else {
                return
            }
            var found = players
            if let details = details {
                let artwork = details.artwork.flatMap { NSImage(data: $0) }
                let app = NSRunningApplication(processIdentifier: details.processID)
                let bundleID = app?.bundleIdentifier ?? ""
                let index = found.firstIndex {
                    $0.title == details.title
                        || Self.players.contains { $0.bundleID == bundleID }
                }
                if let index = index {
                    // Already listed as Spotify or Music: only borrow the cover.
                    if found[index].title == details.title, found[index].artwork == nil {
                        found[index].artwork = artwork
                    }
                } else if !Self.players.contains(where: { $0.bundleID == bundleID }) {
                    let appName = app?.localizedName ?? "Media"
                    found.append(MediaSource(
                        kind: .system,
                        title: details.title,
                        detail: details.artist.isEmpty ? appName : "\(details.artist) · \(appName)",
                        duration: details.duration,
                        elapsed: details.elapsed,
                        isPlaying: details.isPlaying,
                        artwork: artwork
                    ))
                }
            }
            self.publish(found)
        }
    }

    private func publish(_ found: [MediaSource]) {
        var result = found
        for index in result.indices {
            guard result[index].artwork == nil, let url = result[index].artworkURL else {
                continue
            }
            if let image = artworkCache[url] {
                result[index].artwork = image
            } else {
                loadArtwork(url)
            }
        }
        sources = result
        isRefreshing = false
        didChange?()
    }

    /// Spotify only gives a web address for the cover.
    private func loadArtwork(_ url: URL) {
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let data = data, let image = NSImage(data: data) else {
                return
            }
            DispatchQueue.main.async {
                self?.artworkCache[url] = image
            }
        }.resume()
    }

    // MARK: AppleScript

    private static func query(kind: MediaSource.Kind, bundleID: String, name: String) -> MediaSource? {
        // Whole seconds only: with a Swedish locale AppleScript writes decimals with a comma.
        let duration = kind == .spotify ? "((duration of t) div 1000)" : "(round (duration of t))"
        let artwork = kind == .spotify ? "(artwork url of t)" : "\"\""
        let script = """
        tell application id "\(bundleID)"
            set s to player state as text
            if s is "stopped" then return ""
            set t to current track
            return s & linefeed & (name of t) & linefeed & (artist of t) & linefeed & \(duration) & linefeed & (round (player position) rounding down) & linefeed & \(artwork)
        end tell
        """
        let result = run(script)
        if result.isDenied {
            return MediaSource(
                kind: kind,
                title: name,
                detail: "Allow in Security & Privacy › Automation",
                isControllable: false
            )
        }
        let lines = result.output.components(separatedBy: "\n")
        guard lines.count >= 5, !lines[1].isEmpty else {
            return nil
        }
        return MediaSource(
            kind: kind,
            title: lines[1],
            detail: lines[2].isEmpty ? name : "\(lines[2]) · \(name)",
            duration: Double(lines[3]) ?? 0,
            elapsed: Double(lines[4]) ?? 0,
            isPlaying: lines[0] == "playing",
            artworkURL: lines.count > 5 && !lines[5].isEmpty ? URL(string: lines[5]) : nil
        )
    }

    private static func run(_ script: String) -> (output: String, isDenied: Bool) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]
        let output = Pipe()
        let errors = Pipe()
        process.standardOutput = output
        process.standardError = errors
        do {
            try process.run()
        } catch {
            return ("", false)
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        let errorData = errors.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let message = String(data: errorData, encoding: .utf8) ?? ""
        return (String(data: data, encoding: .utf8) ?? "", message.contains("-1743"))
    }
}
