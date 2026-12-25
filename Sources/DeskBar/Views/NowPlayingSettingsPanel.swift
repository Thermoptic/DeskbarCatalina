import AppKit

/// WinDock: the rows of the "Now playing" box in Settings > Widgets.
final class NowPlayingSettingsPanel: NSObject {
    private let settings = NowPlayingSettings.shared
    private var handlers: [ObjectIdentifier: (NSControl) -> Void] = [:]

    var rows: [NSView] {
        let widthTitles = NowPlayingSettings.textWidthChoices.map { "\($0) points" }
        let widthIndex = NowPlayingSettings.textWidthChoices.firstIndex(of: settings.textWidth) ?? 1
        return [
            checkbox("Show the now playing widget", settings.showWidget) { [weak self] value in
                self?.settings.showWidget = value
            },
            note("Previous, play/pause and next for whatever is playing: Music, Spotify, or a video or song in a browser such as YouTube. Folded in it is one music-note button that lights up while something plays."),
            WidgetTintRow(widget: .nowPlaying),
            checkbox("Fold in after pressing a button", settings.collapseAfterUse) { [weak self] value in
                self?.settings.collapseAfterUse = value
            },
            checkbox("Show previous and next buttons", settings.showSkipButtons) { [weak self] value in
                self?.settings.showSkipButtons = value
            },
            checkbox("Show artist and title", settings.showTitle) { [weak self] value in
                self?.settings.showTitle = value
            },
            popup("Width of the text", widthTitles, widthIndex, width: 160) { [weak self] index in
                let choices = NowPlayingSettings.textWidthChoices
                if choices.indices.contains(index) {
                    self?.settings.textWidth = choices[index]
                }
            },
            checkbox("Hide the widget when nothing is playing", settings.hideWhenIdle) { [weak self] value in
                self?.settings.hideWhenIdle = value
            }
        ]
    }

    // MARK: Builders

    private func checkbox(_ title: String, _ isOn: Bool, _ onChange: @escaping (Bool) -> Void) -> NSView {
        let button = NSButton(checkboxWithTitle: title, target: self, action: #selector(controlChanged(_:)))
        button.state = isOn ? .on : .off
        button.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        handlers[ObjectIdentifier(button)] = { control in
            if let button = control as? NSButton {
                onChange(button.state == .on)
            }
        }
        let row = NSStackView(views: [button])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.distribution = .fill
        return row
    }

    private func popup(
        _ title: String,
        _ items: [String],
        _ selected: Int,
        width: CGFloat,
        _ onChange: @escaping (Int) -> Void
    ) -> NSView {
        let label = NSTextField(labelWithString: title)
        label.widthAnchor.constraint(equalToConstant: 160).isActive = true

        let button = NSPopUpButton(frame: .zero, pullsDown: false)
        button.addItems(withTitles: items)
        if items.indices.contains(selected) {
            button.selectItem(at: selected)
        }
        button.target = self
        button.action = #selector(controlChanged(_:))
        button.translatesAutoresizingMaskIntoConstraints = false
        button.widthAnchor.constraint(equalToConstant: width).isActive = true
        handlers[ObjectIdentifier(button)] = { control in
            if let button = control as? NSPopUpButton {
                onChange(button.indexOfSelectedItem)
            }
        }

        let row = NSStackView(views: [label, button])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.distribution = .fill
        row.spacing = 12
        return row
    }

    private func note(_ text: String) -> NSView {
        let label = NSTextField(wrappingLabelWithString: text)
        label.textColor = .secondaryLabelColor
        label.preferredMaxLayoutWidth = 500
        return label
    }

    @objc
    private func controlChanged(_ sender: NSControl) {
        handlers[ObjectIdentifier(sender)]?(sender)
    }
}
