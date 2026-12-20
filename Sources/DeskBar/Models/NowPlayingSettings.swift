import Foundation
import Combine

/// WinDock: settings of the "Now playing" slider widget. Own object and own UserDefaults keys
/// (prefix `windockNowPlaying`), like the other slider widgets.
final class NowPlayingSettings: ObservableObject {
    static let shared = NowPlayingSettings()

    /// Choices for the width of the artist and title text.
    static let textWidthChoices: [Int] = [120, 180, 240, 300]

    private let defaults = UserDefaults.standard

    @Published var showWidget: Bool {
        didSet { defaults.set(showWidget, forKey: "windockNowPlayingShow") }
    }
    @Published var collapsed: Bool {
        didSet { defaults.set(collapsed, forKey: "windockNowPlayingCollapsed") }
    }
    /// Fold the widget in again after one of its buttons was pressed.
    @Published var collapseAfterUse: Bool {
        didSet { defaults.set(collapseAfterUse, forKey: "windockNowPlayingCollapseAfterUse") }
    }
    @Published var showTitle: Bool {
        didSet { defaults.set(showTitle, forKey: "windockNowPlayingShowTitle") }
    }
    @Published var showSkipButtons: Bool {
        didSet { defaults.set(showSkipButtons, forKey: "windockNowPlayingShowSkip") }
    }
    @Published var hideWhenIdle: Bool {
        didSet { defaults.set(hideWhenIdle, forKey: "windockNowPlayingHideWhenIdle") }
    }
    @Published var textWidth: Int {
        didSet { defaults.set(textWidth, forKey: "windockNowPlayingTextWidth") }
    }

    private init() {
        let stored = UserDefaults.standard
        showWidget = stored.object(forKey: "windockNowPlayingShow") as? Bool ?? true
        collapsed = stored.object(forKey: "windockNowPlayingCollapsed") as? Bool ?? true
        collapseAfterUse = stored.object(forKey: "windockNowPlayingCollapseAfterUse") as? Bool ?? false
        showTitle = stored.object(forKey: "windockNowPlayingShowTitle") as? Bool ?? true
        showSkipButtons = stored.object(forKey: "windockNowPlayingShowSkip") as? Bool ?? true
        hideWhenIdle = stored.object(forKey: "windockNowPlayingHideWhenIdle") as? Bool ?? false
        let width = stored.object(forKey: "windockNowPlayingTextWidth") as? Int ?? 180
        textWidth = Self.textWidthChoices.contains(width) ? width : 180
    }
}
