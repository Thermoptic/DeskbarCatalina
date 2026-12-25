import AppKit

/// WinDock: the small "what does this button do" label that appears ABOVE a taskbar button
/// when the mouse rests on it. One shared label for every slider-widget button, so the look and
/// timing are the same everywhere.
///
/// For a new button:
/// - `CaptureToolButton` (and subclasses) already do it: just give it a `toolTip`.
/// - Any other view: `view.installHoverLabel { "Text" }`.
final class HoverLabel {
    static let shared = HoverLabel()

    private static let showDelay: TimeInterval = 0.3
    private static let gap: CGFloat = 6
    private static let horizontalPadding: CGFloat = 10
    private static let verticalPadding: CGFloat = 5

    private var panel: NSPanel?
    private let textField = NSTextField(labelWithString: "")
    private var pendingWork: DispatchWorkItem?
    private weak var currentOwner: NSView?
    private var mouseMonitor: Any?

    /// The mouse entered `view`: show `text` above it after a short pause (at once if another
    /// label is already showing, so moving along a row of buttons feels smooth).
    func schedule(text: String?, for view: NSView) {
        pendingWork?.cancel()
        pendingWork = nil

        guard let text = text, !text.isEmpty else {
            hide()
            return
        }

        currentOwner = view
        installMouseMonitorIfNeeded()

        let work = DispatchWorkItem { [weak self, weak view] in
            guard let self = self, let view = view else {
                return
            }
            self.present(text: text, above: view)
        }
        pendingWork = work

        let alreadyShowing = panel?.isVisible == true
        if alreadyShowing {
            work.perform()
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.showDelay, execute: work)
        }
    }

    /// The mouse left `view` (or it was clicked).
    func cancel(for view: NSView) {
        if currentOwner === view {
            hide()
        }
    }

    func hide() {
        pendingWork?.cancel()
        pendingWork = nil
        currentOwner = nil
        panel?.orderOut(nil)
        if let monitor = mouseMonitor {
            NSEvent.removeMonitor(monitor)
            mouseMonitor = nil
        }
    }

    // MARK: Presenting

    private func installMouseMonitorIfNeeded() {
        guard mouseMonitor == nil else {
            return
        }
        mouseMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]
        ) { [weak self] event in
            self?.hide()
            return event
        }
    }

    private func makePanelIfNeeded() -> NSPanel {
        if let panel = panel {
            return panel
        }

        textField.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        textField.textColor = .labelColor
        textField.lineBreakMode = .byClipping
        textField.usesSingleLineMode = false
        textField.maximumNumberOfLines = 0

        let effect = NSVisualEffectView()
        effect.material = .toolTip
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = 6
        effect.layer?.masksToBounds = true
        effect.addSubview(textField)

        let newPanel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 80, height: 24),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        newPanel.contentView = effect
        newPanel.isOpaque = false
        newPanel.backgroundColor = .clear
        newPanel.hasShadow = true
        newPanel.level = .popUpMenu
        newPanel.ignoresMouseEvents = true
        newPanel.hidesOnDeactivate = false
        newPanel.isReleasedWhenClosed = false
        newPanel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        panel = newPanel
        return newPanel
    }

    private func present(text: String, above view: NSView) {
        guard let window = view.window, view.window?.isVisible == true else {
            hide()
            return
        }

        let panel = makePanelIfNeeded()
        panel.appearance = Porcelain.isCurrent ? NSAppearance(named: .aqua) : nil
        textField.stringValue = text
        textField.sizeToFit()
        let textSize = textField.frame.size
        let size = NSSize(
            width: ceil(textSize.width) + Self.horizontalPadding * 2,
            height: ceil(textSize.height) + Self.verticalPadding * 2
        )
        textField.frame = NSRect(
            x: Self.horizontalPadding,
            y: Self.verticalPadding,
            width: ceil(textSize.width),
            height: ceil(textSize.height)
        )

        let viewRect = window.convertToScreen(view.convert(view.bounds, to: nil))
        let screenFrame = (window.screen ?? NSScreen.main)?.frame ?? viewRect

        var x = viewRect.midX - size.width / 2
        x = max(screenFrame.minX + 4, min(x, screenFrame.maxX - size.width - 4))

        // Above the button; if the taskbar sits at the top of the screen there is no room
        // above, so the label goes below instead.
        var y = viewRect.maxY + Self.gap
        if y + size.height > screenFrame.maxY - 2 {
            y = viewRect.minY - size.height - Self.gap
        }

        panel.setFrame(NSRect(origin: NSPoint(x: x, y: y), size: size), display: true)
        panel.orderFrontRegardless()
    }
}

// MARK: - Any view

/// Invisible view laid over the view that wants a hover label. It ignores clicks (they go to
/// the view underneath) and only watches the mouse, with its own tracking area.
final class HoverLabelTrackingView: NSView {
    private let textProvider: () -> String?

    init(textProvider: @escaping () -> String?) {
        self.textProvider = textProvider
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        ))
    }

    override func mouseEntered(with event: NSEvent) {
        HoverLabel.shared.schedule(text: textProvider(), for: superview ?? self)
    }

    override func mouseExited(with event: NSEvent) {
        HoverLabel.shared.cancel(for: superview ?? self)
    }
}

extension NSView {
    /// Shows `text()` in a small label above this view while the mouse is on it.
    /// Do not combine with the native `toolTip` on the same view (two labels would show).
    func installHoverLabel(_ text: @escaping () -> String?) {
        let overlay = HoverLabelTrackingView(textProvider: text)
        addSubview(overlay)
        NSLayoutConstraint.activate([
            overlay.leadingAnchor.constraint(equalTo: leadingAnchor),
            overlay.trailingAnchor.constraint(equalTo: trailingAnchor),
            overlay.topAnchor.constraint(equalTo: topAnchor),
            overlay.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }
}
