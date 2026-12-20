import AppKit
import Combine

/// WinDock: what is playing right now, and the buttons to control it.
///
/// Reads artist and title through macOS's own "now playing" service (MediaRemote), the same one
/// that feeds the media keys. That covers Music, Spotify and video or music in a browser, such
/// as YouTube. The framework is private, so it is loaded at run time: if it is ever missing the
/// widget still works as three buttons that press the media keys, only without the text.
final class NowPlayingService: ObservableObject {
    static let shared = NowPlayingService()

    enum Command {
        case previous
        case togglePlayPause
        case next

        fileprivate var remoteCode: Int32 {
            switch self {
            case .togglePlayPause: return 2
            case .next: return 4
            case .previous: return 5
            }
        }

        fileprivate var mediaKey: Int32 {
            switch self {
            case .togglePlayPause: return MediaKeys.playPause
            case .next: return MediaKeys.next
            case .previous: return MediaKeys.previous
            }
        }
    }

    @Published private(set) var title = ""
    @Published private(set) var artist = ""
    @Published private(set) var isPlaying = false

    var hasTrack: Bool {
        !title.isEmpty
    }

    /// "Artist – Title", or just the title.
    var summary: String {
        artist.isEmpty ? title : "\(artist) – \(title)"
    }

    private typealias InfoCallback = (CFDictionary?) -> Void
    private typealias PlayingCallback = (Bool) -> Void
    private typealias GetInfoFunction = @convention(c) (DispatchQueue, @escaping InfoCallback) -> Void
    private typealias GetPlayingFunction = @convention(c) (DispatchQueue, @escaping PlayingCallback) -> Void
    private typealias RegisterFunction = @convention(c) (DispatchQueue) -> Void
    private typealias SendCommandFunction = @convention(c) (Int32, CFDictionary?) -> Bool

    private var getInfo: GetInfoFunction?
    private var getPlaying: GetPlayingFunction?
    private var sendCommand: SendCommandFunction?
    private var timer: Timer?
    private var started = false
    private var observers: [NSObjectProtocol] = []

    private init() {
        let path = "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote"
        guard let handle = dlopen(path, RTLD_LAZY) else {
            return
        }
        if let pointer = dlsym(handle, "MRMediaRemoteGetNowPlayingInfo") {
            getInfo = unsafeBitCast(pointer, to: GetInfoFunction.self)
        }
        if let pointer = dlsym(handle, "MRMediaRemoteGetNowPlayingApplicationIsPlaying") {
            getPlaying = unsafeBitCast(pointer, to: GetPlayingFunction.self)
        }
        if let pointer = dlsym(handle, "MRMediaRemoteSendCommand") {
            sendCommand = unsafeBitCast(pointer, to: SendCommandFunction.self)
        }
        if let pointer = dlsym(handle, "MRMediaRemoteRegisterForNowPlayingNotifications") {
            let register = unsafeBitCast(pointer, to: RegisterFunction.self)
            register(DispatchQueue.main)
        }
    }

    /// Starts following what plays. Safe to call more than once.
    func start() {
        guard !started else {
            return
        }
        started = true

        let names = [
            "kMRMediaRemoteNowPlayingInfoDidChangeNotification",
            "kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification",
            "kMRMediaRemoteNowPlayingApplicationDidChangeNotification"
        ]
        for name in names {
            let observer = NotificationCenter.default.addObserver(
                forName: Notification.Name(name),
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.refresh()
            }
            observers.append(observer)
        }

        // A slow safety net in case a notification is missed.
        let timer = Timer(timeInterval: 3, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        refresh()
    }

    func refresh() {
        getInfo?(DispatchQueue.main) { [weak self] info in
            let dictionary = (info as NSDictionary?) as? [String: Any]
            let newTitle = dictionary?["kMRMediaRemoteNowPlayingInfoTitle"] as? String ?? ""
            let newArtist = dictionary?["kMRMediaRemoteNowPlayingInfoArtist"] as? String ?? ""
            self?.apply(title: newTitle, artist: newArtist)
        }
        getPlaying?(DispatchQueue.main) { [weak self] playing in
            self?.applyPlaying(playing)
        }
    }

    func send(_ command: Command) {
        // MediaRemote answers true when a player took the command. Otherwise press the media key.
        let handled = sendCommand?(command.remoteCode, nil) ?? false
        if !handled {
            MediaKeys.press(command.mediaKey)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            self?.refresh()
        }
    }

    func copySummary() {
        guard hasTrack else {
            return
        }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(summary, forType: .string)
    }

    private func apply(title newTitle: String, artist newArtist: String) {
        if title != newTitle {
            title = newTitle
        }
        if artist != newArtist {
            artist = newArtist
        }
    }

    private func applyPlaying(_ playing: Bool) {
        if isPlaying != playing {
            isPlaying = playing
        }
    }
}
