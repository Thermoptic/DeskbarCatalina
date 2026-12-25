import AppKit
import Combine

final class TaskbarPanel: NSPanel {
    private static let bannerHeight: CGFloat = 32
    private static var minimumContentHeight: CGFloat { TaskButtonView.buttonHeight }
    private static let compactHorizontalMargin: CGFloat = 12
    private static let compactMinimumWidth: CGFloat = 420
    private static let compactFallbackWidth: CGFloat = 860
    private static let glassHorizontalMargin: CGFloat = 12
    /// Corner radius of the "Compact" bar, close to the Catalina Dock's.
    private static let compactCornerRadius: CGFloat = 9

    /// Stretchable mask for NSVisualEffectView with rounded top corners and square bottom.
    private static func topRoundedMaskImage(radius: CGFloat) -> NSImage {
        let edge = radius * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            let path = NSBezierPath()
            path.move(to: NSPoint(x: rect.minX, y: rect.minY))
            path.line(to: NSPoint(x: rect.maxX, y: rect.minY))
            path.line(to: NSPoint(x: rect.maxX, y: rect.maxY - radius))
            path.appendArc(withCenter: NSPoint(x: rect.maxX - radius, y: rect.maxY - radius), radius: radius, startAngle: 0, endAngle: 90)
            path.line(to: NSPoint(x: rect.minX + radius, y: rect.maxY))
            path.appendArc(withCenter: NSPoint(x: rect.minX + radius, y: rect.maxY - radius), radius: radius, startAngle: 90, endAngle: 180)
            path.close()
            path.fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: 0, right: radius)
        image.resizingMode = .stretch
        return image
    }

    /// Stretchable mask for NSVisualEffectView with all four corners rounded.
    private static func roundedMaskImage(radius: CGFloat) -> NSImage {
        let edge = radius * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }

    /// Rectangle with only the top two corners rounded (y up), for the Compact shadow.
    private static func topRoundedPath(in rect: NSRect, radius: CGFloat) -> CGPath {
        let r = min(radius, rect.height / 2, rect.width / 2)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY), tangent2End: CGPoint(x: rect.maxX - r, y: rect.maxY), radius: r)
        path.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.maxY - r), radius: r)
        path.closeSubpath()
        return path
    }

    let displayID: CGDirectDisplayID

    private let permissionsManager: PermissionsManager
    private let settings: TaskbarSettings
    private let rootView: TaskbarPanelRootView
    private let chromeShadowView: NSView
    private let visualEffectView: NSVisualEffectView
    /// WinDock: clips the glass to the rounded shape with a shape-layer mask. The blurred
    /// material ignores the layer corner radius (and, on 10.15, the mask image), so
    /// without this the glass stayed square behind the rounded outline.
    private let glassClipView = NSView()
    /// WinDock: draws the outer hairline above the glass. The glass view itself carries no
    /// layer styling (corner radius, border, clipping): on 10.15 that stops its mask image
    /// from shaping the window-server blur, which then stays square.
    private let outlineView = ChromePassthroughView()
    private let themeBackgroundView = TaskbarThemeBackgroundView(frame: .zero)
    /// Inner light rim, 1 px inside the outer outline (Dock style).
    private let innerRimView = NSView(frame: .zero)
    private var isUpdatingChromeLayout = false
    private weak var hostedView: NSView?
    private var cancellables = Set<AnyCancellable>()
    private var pendingNormalizationFrame: NSRect?
    private var frameNormalizationScheduled = false

    init(
        permissionsManager: PermissionsManager,
        settings: TaskbarSettings,
        screen: NSScreen
    ) {
        self.displayID = ScreenGeometry.displayID(for: screen) ?? CGMainDisplayID()
        self.permissionsManager = permissionsManager
        self.settings = settings

        let frame = Self.panelFrame(
            isAccessibilityGranted: permissionsManager.isAccessibilityGranted,
            taskbarHeight: settings.taskbarHeight + TaskbarTheme.floatingGap(for: settings.themeStyle),
            screen: screen
        )

        rootView = TaskbarPanelRootView(settings: settings, frame: NSRect(origin: .zero, size: frame.size))
        rootView.setPreferredCarrierSize(frame.size)
        chromeShadowView = NSView(frame: NSRect(origin: .zero, size: frame.size))
        visualEffectView = NSVisualEffectView(frame: NSRect(origin: .zero, size: frame.size))
        super.init(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        level = .statusBar
        isFloatingPanel = true
        hidesOnDeactivate = false
        // The taskbar stays nonactivating, but its app-name tooltips must work over other apps.
        allowsToolTipsWhenApplicationIsInactive = true
        backgroundColor = .clear
        isMovableByWindowBackground = false
        isOpaque = false
        hasShadow = false

        rootView.autoresizingMask = [.width, .height]
        rootView.wantsLayer = true
        rootView.layer?.backgroundColor = NSColor.clear.cgColor

        // WinDock: no autoresizing for the chrome. Autoresizing stretched the width but kept
        // the old x, so after switching layouts (compact <-> full width) the bar could start
        // mid-screen. The chrome frame is always set explicitly by updateChromeLayout().
        chromeShadowView.autoresizingMask = []
        chromeShadowView.wantsLayer = true
        chromeShadowView.layer?.backgroundColor = NSColor.clear.cgColor

        visualEffectView.blendingMode = .behindWindow
        visualEffectView.state = .active
        visualEffectView.autoresizingMask = []
        themeBackgroundView.frame = visualEffectView.bounds
        themeBackgroundView.autoresizingMask = [.width, .height]
        innerRimView.wantsLayer = true
        innerRimView.layer?.backgroundColor = NSColor.clear.cgColor
        innerRimView.frame = visualEffectView.bounds.insetBy(dx: TaskbarTheme.outlineWidth, dy: TaskbarTheme.outlineWidth)
        innerRimView.autoresizingMask = [.width, .height]
        glassClipView.wantsLayer = true
        glassClipView.autoresizingMask = []
        glassClipView.layer?.backgroundColor = NSColor.clear.cgColor
        // Order (back to front): window-server glass (square layouts only), theme fill,
        // inner rim, content (setContentSubview), outline.
        glassClipView.addSubview(visualEffectView)
        glassClipView.addSubview(themeBackgroundView)
        glassClipView.addSubview(innerRimView)
        outlineView.wantsLayer = true
        outlineView.layer?.backgroundColor = NSColor.clear.cgColor
        outlineView.autoresizingMask = [.width, .height]
        glassClipView.addSubview(outlineView)
        chromeShadowView.addSubview(glassClipView)
        rootView.addSubview(chromeShadowView)
        rootView.chromeView = chromeShadowView
        contentView = rootView
        // Re-derive the chrome from the settings whenever the root view is resized or laid out.
        rootView.layoutHandler = { [weak self] in
            self?.updateChromeLayout(animated: false)
        }
        updateChromeLayout(animated: false)

        settings.$taskbarHeight
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateFrameForCurrentState(animated: true)
            }
            .store(in: &cancellables)

        settings.$layoutMode
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateFrameForCurrentState(animated: false)
                // The content re-plans its width for the new mode on the next pass;
                // lay the chrome out again once it has.
                DispatchQueue.main.async {
                    self?.requestLayoutUpdate(animated: false)
                }
            }
            .store(in: &cancellables)

        applyTheme()
        settings.themeAppearanceChanges
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.applyTheme()
            }
            .store(in: &cancellables)
    }

    /// WinDock: background material, forced appearance, gradient and outline for the theme.
    private func applyTheme() {
        let style = settings.themeStyle
        glassClipView.appearance = TaskbarTheme.appearance(for: style)
        applyBackground()
        applyOutline(cornerRadius: outlineView.layer?.cornerRadius ?? 0)
        updateFrameForCurrentState(animated: false)
        redraw(hostedView)
        NotificationCenter.default.post(name: WidgetTint.didChange, object: nil)
    }

    private func redraw(_ view: NSView?) {
        guard let view = view else {
            return
        }
        view.needsDisplay = true
        view.subviews.forEach { redraw($0) }
    }

    /// The layout in use: the Porcelain themes decide whether the bar is full width.
    static func effectiveLayout(_ mode: DeskBarLayoutMode, style: TaskbarThemeStyle) -> DeskBarLayoutMode {
        switch style {
        case .porcelainFullA, .porcelainFullB:
            return mode.usesGlassChrome ? .fullWidth : mode
        case .porcelainFree:
            return mode == .compactGlass ? .compactGlass : .fullWidthGlass
        default:
            return mode
        }
    }

    private var effectiveLayoutMode: DeskBarLayoutMode {
        Self.effectiveLayout(settings.layoutMode, style: settings.themeStyle)
    }

    /// Square layouts use the window-server glass (blur behind the window). Rounded layouts
    /// draw their own translucent fill inside the clipped shape, because that blur is always
    /// square on 10.15.
    private func applyBackground() {
        let style = settings.themeStyle
        if effectiveLayoutMode.usesGlassChrome {
            let isDark = glassClipView.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            visualEffectView.isHidden = true
            themeBackgroundView.apply(TaskbarTheme.roundedFill(for: style, isDark: isDark), ribs: TaskbarTheme.ribs(for: style), topLine: TaskbarTheme.topLine(for: style))
        } else {
            visualEffectView.isHidden = false
            visualEffectView.material = TaskbarTheme.backgroundMaterial(for: style)
            themeBackgroundView.apply(TaskbarTheme.backgroundGradient(for: style), ribs: TaskbarTheme.ribs(for: style), topLine: TaskbarTheme.topLine(for: style))
        }
    }

    /// Dark outer hairline plus light inner rim, like the Catalina Dock.
    private func applyOutline(cornerRadius: CGFloat) {
        let style = settings.themeStyle
        let width = TaskbarTheme.outlineWidth
        if !Self.framesApproximatelyEqual(outlineView.frame, glassClipView.bounds) {
            outlineView.frame = glassClipView.bounds
        }
        outlineView.layer?.cornerRadius = cornerRadius
        outlineView.layer?.cornerCurve = .continuous
        outlineView.layer?.borderWidth = width
        outlineView.layer?.borderColor = visualEffectView.resolvedCGColor(TaskbarTheme.outlineColor(for: style))

        let rimFrame = visualEffectView.bounds.insetBy(dx: width, dy: width)
        if !Self.framesApproximatelyEqual(innerRimView.frame, rimFrame) {
            innerRimView.frame = rimFrame
        }
        innerRimView.layer?.cornerRadius = max(0, cornerRadius - width)
        innerRimView.layer?.cornerCurve = .continuous
        innerRimView.layer?.borderWidth = width
        innerRimView.layer?.borderColor = visualEffectView.resolvedCGColor(TaskbarTheme.innerRimColor(for: style))
    }

    func setContentSubview(_ view: NSView) {
        hostedView?.removeFromSuperview()
        view.frame = glassClipView.bounds
        view.autoresizingMask = [.width, .height]
        glassClipView.addSubview(view, positioned: .below, relativeTo: outlineView)
        hostedView = view
        updateFrameForCurrentState(animated: false)
    }

    func updateForAccessibilityPermissionChange() {
        updateFrameForCurrentState(animated: true)
    }

    func updateFrame(for screen: NSScreen) {
        updateFrameForCurrentState(animated: true, screen: screen)
    }

    func requestLayoutUpdate(animated: Bool) {
        updateFrameForCurrentState(animated: animated)
    }

    func updateCollectionBehavior(showOverFullScreenApps: Bool) {
        var behavior: NSWindow.CollectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        if showOverFullScreenApps {
            behavior.insert(.fullScreenAuxiliary)
        }

        collectionBehavior = behavior
    }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }

    private func updateFrameForCurrentState(animated: Bool, screen: NSScreen? = nil) {
        let resolvedScreen = screen ??
            ScreenGeometry.screen(for: displayID) ??
            self.screen ??
            NSScreen.screens.first

        let nextFrame = Self.panelFrame(
            isAccessibilityGranted: permissionsManager.isAccessibilityGranted,
            taskbarHeight: settings.taskbarHeight + TaskbarTheme.floatingGap(for: settings.themeStyle),
            screen: resolvedScreen
        )

        rootView.setPreferredCarrierSize(nextFrame.size)
        let frameChanged = !Self.framesApproximatelyEqual(frame, nextFrame)
        if frameChanged {
            setFrame(nextFrame, display: true, animate: false)
        }
        rootView.frame = NSRect(origin: .zero, size: nextFrame.size)

        updateChromeLayout(animated: animated)
        scheduleFrameNormalization(to: nextFrame)
    }

    private func updateChromeLayout(animated: Bool) {
        guard !isUpdatingChromeLayout else {
            return
        }
        isUpdatingChromeLayout = true
        defer { isUpdatingChromeLayout = false }

        let compactContentWidth = effectiveLayoutMode.usesCompactWidth ? self.compactContentWidth() : nil
        var chromeFrame = Self.chromeFrame(
            layoutMode: effectiveLayoutMode,
            compactContentWidth: compactContentWidth,
            bounds: rootView.bounds
        )
        let gap = TaskbarTheme.floatingGap(for: settings.themeStyle)
        chromeFrame.origin.y += gap
        chromeFrame.size.height -= gap

        if !Self.framesApproximatelyEqual(chromeShadowView.frame, chromeFrame) {
            chromeShadowView.frame = chromeFrame
        }

        let clipFrame = chromeShadowView.bounds
        if !Self.framesApproximatelyEqual(glassClipView.frame, clipFrame) {
            glassClipView.frame = clipFrame
        }

        let effectFrame = glassClipView.bounds
        if !Self.framesApproximatelyEqual(visualEffectView.frame, effectFrame) {
            visualEffectView.frame = effectFrame
        }

        if !Self.framesApproximatelyEqual(themeBackgroundView.frame, effectFrame) {
            themeBackgroundView.frame = effectFrame
        }

        let hostedFrame = visualEffectView.bounds
        if let hostedView = hostedView, !Self.framesApproximatelyEqual(hostedView.frame, hostedFrame) {
            hostedView.frame = hostedFrame
        }
        updateVisualStyle(for: chromeFrame)
    }

    private static func panelFrame(
        isAccessibilityGranted: Bool,
        taskbarHeight: CGFloat,
        screen: NSScreen?
    ) -> NSRect {
        guard let screen = screen else {
            return .zero
        }

        let contentHeight = max(taskbarHeight, minimumContentHeight)
        let height = contentHeight + (isAccessibilityGranted ? 0 : bannerHeight)

        return NSRect(
            x: screen.frame.origin.x,
            y: screen.frame.origin.y,
            width: screen.frame.width,
            height: height
        )
    }

    private static func chromeFrame(
        layoutMode: DeskBarLayoutMode,
        compactContentWidth: CGFloat?,
        bounds: NSRect
    ) -> NSRect {
        let width: CGFloat

        switch layoutMode {
        case .fullWidth, .compact:
            // "Centered Tasks" (.compact) is a full-width bar; only the task buttons are centered.
            width = bounds.width
        case .fullWidthGlass:
            width = max(120, bounds.width - glassHorizontalMargin * 2)
        case .compactGlass:
            let maximumWidth = max(120, bounds.width - compactHorizontalMargin * 2)
            let minimumWidth = min(compactMinimumWidth, maximumWidth)
            let desiredWidth = compactContentWidth ?? min(compactFallbackWidth, maximumWidth)
            width = min(max(ceil(desiredWidth), minimumWidth), maximumWidth)
        }

        let originX = bounds.minX + floor((bounds.width - width) / 2)
        return NSRect(
            x: originX,
            y: bounds.minY,
            width: width,
            height: bounds.height
        )
    }

    private func compactContentWidth() -> CGFloat? {
        guard let taskbarContentView = hostedView as? TaskbarContentView else {
            return hostedView?.fittingSize.width
        }

        return taskbarContentView.preferredCompactWidth()
    }

    private func updateVisualStyle(for frame: NSRect) {
        let usesGlassChrome = effectiveLayoutMode.usesGlassChrome
        let isFloating = TaskbarTheme.floatingGap(for: settings.themeStyle) > 0
        // WinDock: "Compact" and "Full Width Rounded" sit on the bottom edge like the Dock:
        // only the two top corners are rounded, with a Dock-like radius.
        let isCompact = !isFloating && (effectiveLayoutMode == .compactGlass || effectiveLayoutMode == .fullWidthGlass)
        let cornerRadius: CGFloat
        if isFloating {
            cornerRadius = Porcelain.floatingCornerRadius
        } else if isCompact {
            cornerRadius = Self.compactCornerRadius
        } else {
            cornerRadius = usesGlassChrome ? min(frame.height / 2, 18) : 0
        }
        let roundedCorners: CACornerMask = isCompact
            ? [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
            : [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner]

        chromeShadowView.layer?.cornerRadius = cornerRadius
        chromeShadowView.layer?.masksToBounds = false
        chromeShadowView.layer?.shadowColor = NSColor.black.cgColor
        chromeShadowView.layer?.shadowOpacity = usesGlassChrome ? 0.28 : 0
        chromeShadowView.layer?.shadowRadius = usesGlassChrome ? 14 : 0
        chromeShadowView.layer?.shadowOffset = NSSize(width: 0, height: 2)
        if !usesGlassChrome {
            chromeShadowView.layer?.shadowPath = nil
        } else if isCompact {
            chromeShadowView.layer?.shadowPath = Self.topRoundedPath(in: chromeShadowView.bounds, radius: cornerRadius)
        } else {
            chromeShadowView.layer?.shadowPath = CGPath(roundedRect: chromeShadowView.bounds, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
        }
        if isCompact {
            // Softer shadow: the bar rests on the screen edge instead of floating.
            chromeShadowView.layer?.shadowOpacity = 0.1
            chromeShadowView.layer?.shadowRadius = 5
            chromeShadowView.layer?.shadowOffset = NSSize(width: 0, height: 0)
        }

        if isFloating {
            chromeShadowView.layer?.shadowOpacity = 0.35
            chromeShadowView.layer?.shadowRadius = 6
            chromeShadowView.layer?.shadowOffset = NSSize(width: 0, height: -2)
        }

        chromeShadowView.layer?.maskedCorners = roundedCorners
        outlineView.layer?.maskedCorners = roundedCorners
        // Clip everything (material, theme gradient, content) to the rounded shape.
        if usesGlassChrome {
            let maskLayer = CAShapeLayer()
            maskLayer.frame = glassClipView.bounds
            maskLayer.path = isCompact
                ? Self.topRoundedPath(in: glassClipView.bounds, radius: cornerRadius)
                : CGPath(roundedRect: glassClipView.bounds, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
            glassClipView.layer?.mask = maskLayer
        } else {
            glassClipView.layer?.mask = nil
        }

        // The blurred material itself ignores the layer's corner radius; a mask image
        // rounds it as well where AppKit supports that.
        if usesGlassChrome {
            visualEffectView.maskImage = isCompact
                ? Self.topRoundedMaskImage(radius: cornerRadius)
                : Self.roundedMaskImage(radius: cornerRadius)
        } else {
            visualEffectView.maskImage = nil
        }
        innerRimView.layer?.maskedCorners = roundedCorners
        applyBackground()
        // WinDock: outline per theme. In full-width mode only the top edge is on screen.
        applyOutline(cornerRadius: cornerRadius)
    }

    private func scheduleFrameNormalization(to frame: NSRect) {
        pendingNormalizationFrame = frame
        guard !frameNormalizationScheduled else {
            return
        }

        frameNormalizationScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self = self else {
                return
            }

            self.frameNormalizationScheduled = false
            guard let frame = self.pendingNormalizationFrame else {
                return
            }
            self.pendingNormalizationFrame = nil
            self.normalizeFrame(to: frame)
        }
    }

    private func normalizeFrame(to frame: NSRect) {
        if !Self.framesApproximatelyEqual(self.frame, frame) {
            setFrame(frame, display: true, animate: false)
        }

        let rootFrame = NSRect(origin: .zero, size: frame.size)
        if !Self.framesApproximatelyEqual(rootView.frame, rootFrame) {
            rootView.frame = rootFrame
        }

        updateChromeLayout(animated: false)
        hostedView?.needsLayout = true
    }

    private static func framesApproximatelyEqual(_ lhs: NSRect, _ rhs: NSRect) -> Bool {
        abs(lhs.origin.x - rhs.origin.x) < 0.5 &&
            abs(lhs.origin.y - rhs.origin.y) < 0.5 &&
            abs(lhs.size.width - rhs.size.width) < 0.5 &&
            abs(lhs.size.height - rhs.size.height) < 0.5
    }

}

private extension DeskBarLayoutMode {
    /// WinDock: only Compact (.compactGlass) shrinks the bar. "Centered Tasks" (.compact) is a
    /// full-width bar whose task buttons are centered; TaskbarContentView does the centering.
    var usesCompactWidth: Bool {
        self == .compactGlass
    }

    var usesGlassChrome: Bool {
        self == .compactGlass || self == .fullWidthGlass
    }

    var limitsHitTestingToChrome: Bool {
        usesCompactWidth || usesGlassChrome
    }
}

private final class TaskbarPanelRootView: NSView {
    private let settings: TaskbarSettings
    weak var chromeView: NSView?
    /// WinDock: re-lays out the chrome; called after every resize and layout pass.
    var layoutHandler: (() -> Void)?
    private var preferredCarrierSize: NSSize?

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        layoutHandler?()
    }

    override func layout() {
        super.layout()
        layoutHandler?()
    }

    init(settings: TaskbarSettings, frame frameRect: NSRect) {
        self.settings = settings
        super.init(frame: frameRect)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        if TaskbarPanel.effectiveLayout(settings.layoutMode, style: settings.themeStyle).limitsHitTestingToChrome,
           let chromeView = chromeView,
           !chromeView.frame.contains(point) {
            return nil
        }

        return super.hitTest(point)
    }

    override var fittingSize: NSSize {
        if let preferredCarrierSize = preferredCarrierSize, !settings.layoutMode.usesCompactWidth {
            return preferredCarrierSize
        }

        return super.fittingSize
    }

    override var intrinsicContentSize: NSSize {
        if let preferredCarrierSize = preferredCarrierSize, !settings.layoutMode.usesCompactWidth {
            return preferredCarrierSize
        }

        return super.intrinsicContentSize
    }

    func setPreferredCarrierSize(_ size: NSSize) {
        preferredCarrierSize = size
        invalidateIntrinsicContentSize()
    }
}

/// WinDock: decorative overlay (the bar's outline) that never takes mouse events.
final class ChromePassthroughView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}
