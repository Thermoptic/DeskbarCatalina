import AppKit

/// WinDock: "About DeskBar" (menu bar hexagon > About DeskBar…): app icon, name, version,
/// build date, this edition with its GitHub link, and the original DeskBar and its author.
final class AboutWindowController: NSWindowController {
    static let shared = AboutWindowController()

    private static let editionURL = URL(string: "https://github.com/Thermoptic/DeskbarCatalina")!
    private static let manualURL = URL(string: "https://github.com/Thermoptic/DeskbarCatalina/blob/main/MANUAL.md")!
    private static let originalURL = URL(string: "https://github.com/rajeshgoli/deskbar")!
    private static let originalAuthorURL = URL(string: "https://github.com/rajeshgoli")!

    private init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 420),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: true
        )
        window.title = "About DeskBar"
        window.isReleasedWhenClosed = false
        super.init(window: window)
        window.contentView = Self.makeContent()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show() {
        guard let window = window else {
            return
        }
        if !window.isVisible {
            window.center()
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    // MARK: Content

    private static func makeContent() -> NSView {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "?"
        let buildDate = info["DeskBarBuildDate"] as? String

        let iconView = NSImageView()
        iconView.image = NSApp.applicationIconImage
        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.widthAnchor.constraint(equalToConstant: 96).isActive = true
        iconView.heightAnchor.constraint(equalToConstant: 96).isActive = true

        let title = label("DeskBar", font: .systemFont(ofSize: 22, weight: .bold))
        let subtitle = label("Catalina Edition", font: .systemFont(ofSize: 14, weight: .medium), color: .secondaryLabelColor)

        var versionText = "Version \(version)"
        if let buildDate = buildDate, !buildDate.isEmpty, !buildDate.hasPrefix("__") {
            versionText += " · Built \(buildDate)"
        }
        let versionLabel = label(versionText, font: .systemFont(ofSize: 12), color: .secondaryLabelColor)
        let tagline = label("A Windows-style taskbar for macOS 10.15 Catalina", font: .systemFont(ofSize: 12))

        let edition = section(
            heading: "Catalina Edition by Thermoptic",
            links: [
                ("github.com/Thermoptic/DeskbarCatalina", editionURL),
                ("User manual", manualURL)
            ]
        )
        let original = section(
            heading: "Based on DeskBar by Rajesh Goli",
            links: [
                ("github.com/rajeshgoli/deskbar", originalURL),
                ("github.com/rajeshgoli", originalAuthorURL)
            ]
        )

        let copyright = label(
            "© \(Calendar.current.component(.year, from: Date())) Thermoptic. Original DeskBar © Rajesh Goli.",
            font: .systemFont(ofSize: 10),
            color: .tertiaryLabelColor
        )

        let okButton = NSButton(title: "OK", target: nil, action: #selector(NSWindow.performClose(_:)))
        okButton.keyEquivalent = "\r"
        okButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 80).isActive = true

        let stack = NSStackView(views: [
            iconView, title, subtitle, versionLabel, tagline,
            separator(), edition, original, separator(), copyright, okButton
        ])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 6
        stack.setCustomSpacing(10, after: iconView)
        stack.setCustomSpacing(2, after: title)
        stack.setCustomSpacing(10, after: subtitle)
        stack.setCustomSpacing(4, after: versionLabel)
        stack.setCustomSpacing(14, after: copyright)
        stack.edgeInsets = NSEdgeInsets(top: 22, left: 24, bottom: 20, right: 24)
        stack.translatesAutoresizingMaskIntoConstraints = false

        let content = NSView()
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            content.widthAnchor.constraint(equalToConstant: 380)
        ])
        return content
    }

    private static func label(_ text: String, font: NSFont, color: NSColor = .labelColor) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = font
        field.textColor = color
        field.alignment = .center
        return field
    }

    private static func section(heading: String, links: [(String, URL)]) -> NSView {
        var views: [NSView] = [label(heading, font: .systemFont(ofSize: 12, weight: .semibold))]
        for (title, url) in links {
            views.append(LinkButton(title: title, url: url))
        }
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 2
        stack.edgeInsets = NSEdgeInsets(top: 4, left: 0, bottom: 6, right: 0)
        return stack
    }

    private static func separator() -> NSView {
        let box = NSBox()
        box.boxType = .separator
        box.translatesAutoresizingMaskIntoConstraints = false
        box.widthAnchor.constraint(equalToConstant: 280).isActive = true
        return box
    }
}

/// A borderless button that looks like a web link and opens its URL.
private final class LinkButton: NSButton {
    private let url: URL

    init(title: String, url: URL) {
        self.url = url
        super.init(frame: .zero)
        isBordered = false
        setButtonType(.momentaryChange)
        attributedTitle = NSAttributedString(string: title, attributes: [
            .foregroundColor: NSColor.linkColor,
            .underlineStyle: NSUnderlineStyle.single.rawValue,
            .font: NSFont.systemFont(ofSize: 12)
        ])
        toolTip = url.absoluteString
        target = self
        action = #selector(openLink(_:))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .pointingHand)
    }

    @objc
    private func openLink(_ sender: Any?) {
        NSWorkspace.shared.open(url)
    }
}
