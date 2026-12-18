import AppKit
import Combine

/// Window thumbnails for hover previews and the Option+Tab switcher.
///
/// WinDock / Catalina: upstream used ScreenCaptureKit (macOS 12.3+) and async/await.
/// This version uses `CGWindowListCreateImage`, available on macOS 10.5+, and plain
/// completion handlers. Captures run on a background queue; completions are
/// always delivered on the main queue. On Catalina window images need the Screen
/// Recording permission, exactly as with ScreenCaptureKit.
final class ThumbnailService: ObservableObject {
    typealias Completion = (NSImage?) -> Void

    @Published var isScreenRecordingGranted: Bool

    private let cacheTTL: TimeInterval = 2
    private var cache: [CGWindowID: CachedThumbnail] = [:]
    private let checkScreenCaptureAccess: () -> Bool
    private let captureQueue = DispatchQueue(label: "com.deskbar.thumbnail-capture", qos: .userInitiated)

    init(checkScreenCaptureAccess: @escaping () -> Bool = { CGPreflightScreenCaptureAccess() }) {
        self.checkScreenCaptureAccess = checkScreenCaptureAccess
        isScreenRecordingGranted = checkScreenCaptureAccess()
    }

    func refreshScreenRecordingPermission() {
        isScreenRecordingGranted = checkScreenCaptureAccess()
    }

    @discardableResult
    func requestScreenRecordingPermission() -> Bool {
        if checkScreenCaptureAccess() {
            isScreenRecordingGranted = true
            return true
        }

        let granted = CGRequestScreenCaptureAccess()
        isScreenRecordingGranted = granted
        return granted
    }

    /// Captures a thumbnail of one window. Must be called on the main queue;
    /// `completion` is called on the main queue.
    func captureThumbnail(
        windowID: CGWindowID,
        size: CGSize = CGSize(width: 200, height: 200),
        completion: @escaping Completion
    ) {
        guard windowID != 0 else {
            completion(nil)
            return
        }

        pruneExpiredCache()

        guard checkScreenCaptureAccess() else {
            isScreenRecordingGranted = false
            // A capture attempt here could prompt even though this was only a hover.
            completion(nil)
            return
        }

        isScreenRecordingGranted = true

        if let cached = cachedThumbnail(windowID: windowID) {
            completion(cached)
            return
        }

        captureQueue.async { [weak self] in
            let image = ThumbnailService.renderThumbnail(windowID: windowID, size: size)

            DispatchQueue.main.async {
                guard let self = self else {
                    completion(image)
                    return
                }

                if let image = image {
                    self.cache[windowID] = CachedThumbnail(
                        image: image,
                        expirationDate: Date().addingTimeInterval(self.cacheTTL)
                    )
                }
                completion(image)
            }
        }
    }

    func cachedThumbnail(windowID: CGWindowID) -> NSImage? {
        guard windowID != 0 else {
            return nil
        }

        pruneExpiredCache()
        guard let cached = cache[windowID], cached.expirationDate > Date() else {
            return nil
        }

        return cached.image
    }

    private func pruneExpiredCache() {
        let now = Date()
        cache = cache.filter { $0.value.expirationDate > now }
    }

    /// Thread-safe: only CoreGraphics calls, no shared state.
    private static func renderThumbnail(windowID: CGWindowID, size: CGSize) -> NSImage? {
        guard let cgImage = CGWindowListCreateImage(
            .null,
            .optionIncludingWindow,
            windowID,
            [.boundsIgnoreFraming, .bestResolution]
        ) else {
            return nil
        }

        let sourceWidth = CGFloat(cgImage.width)
        let sourceHeight = CGFloat(cgImage.height)
        // A window with no backing store (e.g. minimized on some apps) comes back as 1x1.
        guard sourceWidth > 1, sourceHeight > 1, size.width > 0, size.height > 0 else {
            return nil
        }

        // Aspect-fit inside the requested size, at 2x for Retina sharpness.
        let scale = min(size.width / sourceWidth, size.height / sourceHeight)
        let fittedSize = CGSize(
            width: max(1, (sourceWidth * scale).rounded()),
            height: max(1, (sourceHeight * scale).rounded())
        )
        let pixelWidth = Int(fittedSize.width * 2)
        let pixelHeight = Int(fittedSize.height * 2)

        guard
            let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil,
                width: pixelWidth,
                height: pixelHeight,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        else {
            return NSImage(cgImage: cgImage, size: fittedSize)
        }

        context.interpolationQuality = .high
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight))

        guard let scaledImage = context.makeImage() else {
            return NSImage(cgImage: cgImage, size: fittedSize)
        }

        return NSImage(cgImage: scaledImage, size: fittedSize)
    }
}

private struct CachedThumbnail {
    let image: NSImage
    let expirationDate: Date
}
