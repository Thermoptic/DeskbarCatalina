import AppKit

/// WinDock: the rows of the "Screen capture" boxes in Settings > Widgets. Built here, not in
/// SettingsView, so that file does not grow by another 40 outlets. SettingsView puts each
/// row list in its own group box.
final class ScreenCaptureSettingsPanel: NSObject {
    private let settings = ScreenCaptureSettings.shared
    private var handlers: [ObjectIdentifier: (NSControl) -> Void] = [:]
    private let folderLabel = NSTextField(labelWithString: "")

    override init() {
        super.init()
        folderLabel.lineBreakMode = .byTruncatingMiddle
        folderLabel.textColor = .secondaryLabelColor
        folderLabel.translatesAutoresizingMaskIntoConstraints = false
        folderLabel.widthAnchor.constraint(equalToConstant: 300).isActive = true
        updateFolderLabel()
    }

    // MARK: Row groups

    var widgetRows: [NSView] {
        [
            checkbox("Show the screen capture widget", settings.showWidget) { [weak self] value in
                self?.settings.showWidget = value
            },
            note("Next to the system resources. Collapse it to a single camera button with the arrow, or right-click it for the same actions as a menu."),
            WidgetTintRow(widget: .screenCapture),
            checkbox("Fold in after pressing a button", settings.collapseAfterUse) { [weak self] value in
                self?.settings.collapseAfterUse = value
            },
            checkbox("Capture selected area", settings.showSelection) { [weak self] value in
                self?.settings.showSelection = value
            },
            checkbox("Capture window", settings.showWindow) { [weak self] value in
                self?.settings.showWindow = value
            },
            checkbox("Capture whole screen", settings.showScreen) { [weak self] value in
                self?.settings.showScreen = value
            },
            checkbox("Record screen", settings.showRecord) { [weak self] value in
                self?.settings.showRecord = value
            },
            checkbox("Copy text from screen (OCR)", settings.showText) { [weak self] value in
                self?.settings.showText = value
            },
            checkbox("Pick colour", settings.showColor) { [weak self] value in
                self?.settings.showColor = value
            },
            checkbox("Recent captures box", settings.showRecents) { [weak self] value in
                self?.settings.showRecents = value
            }
        ]
    }

    var captureRows: [NSView] {
        let saveTitles = CaptureSaveMode.allCases.map { $0.title }
        let formatTitles = CaptureImageFormat.allCases.map { $0.title }
        let delayTitles = ScreenCaptureSettings.delayChoices.map { $0 == 0 ? "No delay" : "\($0) seconds" }
        let saveIndex = CaptureSaveMode.allCases.firstIndex(of: settings.saveMode) ?? 0
        let formatIndex = CaptureImageFormat.allCases.firstIndex(of: settings.format) ?? 0
        let delayIndex = ScreenCaptureSettings.delayChoices.firstIndex(of: settings.delay) ?? 0
        return [
            popup("After recording", saveTitles, saveIndex, width: 330) { [weak self] index in
                let modes = CaptureSaveMode.allCases
                if modes.indices.contains(index) {
                    self?.settings.saveMode = modes[index]
                }
            },
            note("Pictures: click a button to save a file, middle-click to copy to the clipboard only. Copied pictures are still kept in a private history folder (the latest 60), so they show up in the recent captures box."),
            folderRow(),
            popup("Picture format", formatTitles, formatIndex, width: 260) { [weak self] index in
                let formats = CaptureImageFormat.allCases
                if formats.indices.contains(index) {
                    self?.settings.format = formats[index]
                }
            },
            popup("Timer", delayTitles, delayIndex, width: 160) { [weak self] index in
                let choices = ScreenCaptureSettings.delayChoices
                if choices.indices.contains(index) {
                    self?.settings.delay = choices[index]
                }
            },
            note("The timer counts down before the whole screen or a window is captured. A selected area is taken at once."),
            checkbox("Include the mouse pointer (whole screen)", settings.includeCursor) { [weak self] value in
                self?.settings.includeCursor = value
            },
            checkbox("Include the window's shadow", settings.windowShadow) { [weak self] value in
                self?.settings.windowShadow = value
            },
            checkbox("Play the shutter sound", settings.playSound) { [weak self] value in
                self?.settings.playSound = value
            },
            checkbox("Show a small note after each capture", settings.showToast) { [weak self] value in
                self?.settings.showToast = value
            },
            checkbox("Open the picture in its app after capturing", settings.openAfterCapture) { [weak self] value in
                self?.settings.openAfterCapture = value
            },
            checkbox("Record sound from the microphone with screen recordings", settings.recordAudio) { [weak self] value in
                self?.settings.recordAudio = value
            }
        ]
    }

    var recentsRows: [NSView] {
        let countTitles = ScreenCaptureSettings.recentCountChoices.map { "\($0) pictures" }
        let countIndex = ScreenCaptureSettings.recentCountChoices.firstIndex(of: settings.recentCount) ?? 1
        return [
            popup("Show the latest", countTitles, countIndex, width: 160) { [weak self] index in
                let choices = ScreenCaptureSettings.recentCountChoices
                if choices.indices.contains(index) {
                    self?.settings.recentCount = choices[index]
                }
            },
            checkbox("Include screen recordings", settings.recentsIncludeRecordings) { [weak self] value in
                self?.settings.recentsIncludeRecordings = value
            },
            checkbox("Close the box after copying a picture", settings.recentsCloseAfterCopy) { [weak self] value in
                self?.settings.recentsCloseAfterCopy = value
            },
            note("Click a picture to copy it to the clipboard. Option-click copies its file path, and you can drag a picture into any app. Right-click for Copy File, Open, Show in Finder and Move to Trash. The box also lists screenshots taken with the macOS keyboard shortcuts, as long as they go to the capture folder.")
        ]
    }

    var extraRows: [NSView] {
        let formatTitles = CaptureColorFormat.allCases.map { $0.title }
        let formatIndex = CaptureColorFormat.allCases.firstIndex(of: settings.colorFormat) ?? 0
        return [
            popup("Colour format", formatTitles, formatIndex, width: 260) { [weak self] index in
                let formats = CaptureColorFormat.allCases
                if formats.indices.contains(index) {
                    self?.settings.colorFormat = formats[index]
                }
            },
            note("Pick colour shows a magnifier; click any pixel on the screen to copy its colour code. The last eight colours are in the widget's right-click menu."),
            note("Copy text from screen: drag over any text, and it is read and copied as plain text. English, French, German, Italian, Spanish and Portuguese are recognised best on macOS Catalina; letters such as å, ä and ö may come out wrong.")
        ]
    }

    // MARK: Folder row

    private func folderRow() -> NSView {
        let label = NSTextField(labelWithString: "Save in")
        label.widthAnchor.constraint(equalToConstant: 160).isActive = true

        let chooseButton = NSButton(title: "Choose…", target: self, action: #selector(chooseFolder(_:)))
        let defaultButton = NSButton(title: "macOS default", target: self, action: #selector(useDefaultFolder(_:)))
        let buttons = NSStackView(views: [chooseButton, defaultButton])
        buttons.orientation = .horizontal
        buttons.spacing = 8

        let column = NSStackView(views: [folderLabel, buttons])
        column.orientation = .vertical
        column.alignment = .leading
        column.spacing = 6

        let row = NSStackView(views: [label, column])
        row.orientation = .horizontal
        row.alignment = .top
        row.spacing = 12
        return row
    }

    private func updateFolderLabel() {
        let path = (settings.captureFolder.path as NSString).abbreviatingWithTildeInPath
        folderLabel.stringValue = settings.usesSystemFolder ? path + "  (macOS default)" : path
    }

    @objc
    private func chooseFolder(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose"
        panel.directoryURL = settings.captureFolder
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url else {
                return
            }
            self?.settings.folderPath = url.path
            self?.updateFolderLabel()
        }
    }

    @objc
    private func useDefaultFolder(_ sender: Any?) {
        settings.folderPath = ""
        updateFolderLabel()
    }

    // MARK: Row builders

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
