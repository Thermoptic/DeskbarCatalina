import AppKit

class SettingsWindowController: NSWindowController {
    private static let frameName = "DeskBarSettingsWindow"

    convenience init(
        settings: TaskbarSettings,
        blacklistManager: BlacklistManager,
        pinnedAppManager: PinnedAppManager
    ) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 660, height: 560),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "DeskBar Settings"
        window.contentMinSize = NSSize(width: 600, height: 420)
        window.isReleasedWhenClosed = false
        self.init(window: window)

        let settingsView = SettingsView(
            settings: settings,
            pinnedAppManager: pinnedAppManager,
            blacklistManager: blacklistManager
        )
        window.contentView = settingsView

        // Remember size and position between launches; first time: centred.
        if !window.setFrameUsingName(Self.frameName) {
            window.setContentSize(NSSize(width: 660, height: 560))
            window.center()
        }
        window.setFrameAutosaveName(Self.frameName)
    }
}
