import AppKit
import AVFoundation
import Combine
import Vision

/// WinDock: everything the Screen Capture widget does. Captures run through the system
/// tool /usr/sbin/screencapture (it needs the same Screen Recording permission DeskBar
/// already asks for), so the result is identical to the macOS shortcuts.

enum CaptureKind {
    case selection
    case window
    case screen
}

struct CaptureItem {
    let url: URL
    let date: Date
    let isVideo: Bool
}

final class ScreenCaptureService: ObservableObject {
    static let shared = ScreenCaptureService()

    private static let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "gif", "tiff", "tif", "heic", "bmp"]
    private static let videoExtensions: Set<String> = ["mov", "mp4", "m4v"]
    /// File names macOS gives its own screenshots, in several system languages.
    private static let namePrefixes = [
        "Screen Shot", "Screenshot", "Screen Recording",
        "Skärmavbild", "Skärminspelning", "Bildschirmfoto", "Bildschirmaufnahme",
        "Capture d", "Enregistrement", "Captura de pantalla", "Grabación de pantalla",
        "Schermafbeelding", "Schermopname"
    ]
    private static let maxHistoryFiles = 60

    private let settings = ScreenCaptureSettings.shared
    private var captureProcess: Process?
    private var recordingProcess: Process?
    private var recordingTimer: Timer?
    private var recordingStart = Date()
    private var colorSampler: NSColorSampler?
    private let thumbnailCache = NSCache<NSString, NSImage>()

    @Published private(set) var isRecording = false
    @Published private(set) var recordingSeconds = 0

    private init() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.recordingProcess?.interrupt()
        }
    }

    // MARK: Pictures

    /// A picture either becomes a file (click) or goes to the clipboard only (middle-click).
    /// `noteAbove` is the pressed button's place on screen, taken before the widget can fold in.
    func capture(_ kind: CaptureKind, anchor: NSView, toClipboard: Bool, noteAbove: NSRect?) {
        guard captureProcess == nil, recordingProcess == nil else {
            NSSound.beep()
            return
        }
        let ext = settings.format.rawValue
        let mode: CaptureSaveMode = toClipboard ? .clipboardOnly : .fileOnly
        let url = outputURL(prefix: "Screen Shot", ext: ext, inHistory: toClipboard)

        var arguments: [String] = ["-t", ext]
        switch kind {
        case .selection:
            arguments.append("-i")
        case .window:
            arguments.append("-i")
            arguments.append("-W")
            if !settings.windowShadow {
                arguments.append("-o")
            }
            appendDelay(to: &arguments)
        case .screen:
            if let display = displayNumber(for: anchor) {
                arguments.append("-D")
                arguments.append(String(display))
            }
            if settings.includeCursor {
                arguments.append("-C")
            }
            appendDelay(to: &arguments)
        }
        if !settings.playSound {
            arguments.append("-x")
        }
        arguments.append(url.path)

        runCapture(arguments: arguments) { [weak self] in
            self?.finishCapture(url: url, isVideo: false, mode: mode, anchor: anchor, noteAbove: noteAbove)
        }
    }

    private func appendDelay(to arguments: inout [String]) {
        if settings.delay > 0 {
            arguments.append("-T")
            arguments.append(String(settings.delay))
        }
    }

    private func runCapture(arguments: [String], completion: @escaping () -> Void) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = arguments
        process.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async {
                self?.captureProcess = nil
                completion()
            }
        }
        do {
            captureProcess = process
            try process.run()
        } catch {
            captureProcess = nil
            NSSound.beep()
        }
    }

    private func finishCapture(url: URL, isVideo: Bool, mode: CaptureSaveMode, anchor: NSView, noteAbove: NSRect? = nil) {
        guard Self.fileHasContent(url) else {
            // Cancelled with Esc: nothing was written.
            return
        }
        if mode != .fileOnly {
            copyToPasteboard(url, isVideo: isVideo)
        }
        if mode == .clipboardOnly {
            pruneHistory()
        }
        if settings.openAfterCapture {
            NSWorkspace.shared.open(url)
        }
        if settings.showToast {
            let message: String
            let folder = url.deletingLastPathComponent()
            let isDesktop = folder.standardizedFileURL.path
                == FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first?.standardizedFileURL.path
            let place = isDesktop ? "desktop" : folder.lastPathComponent
            switch mode {
            case .fileAndClipboard: message = isVideo ? "Recording saved" : "Copied and saved"
            case .clipboardOnly: message = "Copied to clipboard"
            case .fileOnly: message = "Saved to \(place)"
            }
            CaptureToast.shared.show(image: thumbnailNow(for: url, isVideo: isVideo, size: 96), text: message, anchor: anchor, anchorRect: noteAbove)
        }
    }

    // MARK: Recording

    func toggleRecording(anchor: NSView) {
        if let process = recordingProcess {
            process.interrupt()
            return
        }
        guard captureProcess == nil else {
            NSSound.beep()
            return
        }
        let url = outputURL(prefix: "Screen Recording", ext: "mov", inHistory: settings.saveMode == .clipboardOnly)
        var arguments: [String] = ["-v"]
        if settings.recordAudio {
            arguments.append("-g")
        }
        if let display = displayNumber(for: anchor) {
            arguments.append("-D")
            arguments.append(String(display))
        }
        if !settings.playSound {
            arguments.append("-x")
        }
        arguments.append(url.path)

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = arguments
        process.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async {
                self?.recordingDidEnd(url: url, anchor: anchor)
            }
        }
        do {
            try process.run()
        } catch {
            NSSound.beep()
            return
        }
        recordingProcess = process
        recordingStart = Date()
        recordingSeconds = 0
        isRecording = true
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            guard let self = self else {
                return
            }
            self.recordingSeconds = Int(Date().timeIntervalSince(self.recordingStart))
        }
        RunLoop.main.add(timer, forMode: .common)
        recordingTimer = timer
    }

    private func recordingDidEnd(url: URL, anchor: NSView) {
        recordingTimer?.invalidate()
        recordingTimer = nil
        recordingProcess = nil
        isRecording = false
        finishCapture(url: url, isVideo: true, mode: settings.saveMode, anchor: anchor)
    }

    // MARK: Text (OCR)

    func captureText(anchor: NSView) {
        guard captureProcess == nil, recordingProcess == nil else {
            NSSound.beep()
            return
        }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("deskbar-ocr-\(UUID().uuidString).png")
        runCapture(arguments: ["-i", "-x", "-t", "png", url.path]) { [weak self] in
            guard let self = self, Self.fileHasContent(url) else {
                return
            }
            self.recognizeText(in: url) { text in
                try? FileManager.default.removeItem(at: url)
                let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.isEmpty {
                    CaptureToast.shared.show(image: nil, text: "No text found", anchor: anchor)
                    return
                }
                self.copyText(trimmed)
                let count = trimmed.count
                CaptureToast.shared.show(image: nil, text: "Copied \(count) characters of text", anchor: anchor)
            }
        }
    }

    private func recognizeText(in url: URL, completion: @escaping (String) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            var recognized = ""
            if let image = NSImage(contentsOf: url),
               let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) {
                let request = VNRecognizeTextRequest { request, _ in
                    let observations = request.results as? [VNRecognizedTextObservation] ?? []
                    let lines = observations.compactMap { $0.topCandidates(1).first?.string }
                    recognized = lines.joined(separator: "\n")
                }
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = true
                let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
                try? handler.perform([request])
            }
            DispatchQueue.main.async {
                completion(recognized)
            }
        }
    }

    // MARK: Colors

    func pickColor(anchor: NSView) {
        let sampler = NSColorSampler()
        colorSampler = sampler
        sampler.show { [weak self] color in
            guard let self = self else {
                return
            }
            self.colorSampler = nil
            guard let color = color else {
                return
            }
            let text = Self.colorString(color, format: self.settings.colorFormat)
            self.copyText(text)
            self.settings.addRecentColor(text)
            CaptureToast.shared.show(image: Self.swatch(color), text: "Copied \(text)", anchor: anchor)
        }
    }

    func copyRecentColor(_ text: String, anchor: NSView) {
        copyText(text)
        CaptureToast.shared.show(image: nil, text: "Copied \(text)", anchor: anchor)
    }

    static func colorString(_ color: NSColor, format: CaptureColorFormat) -> String {
        let rgb = color.usingColorSpace(.sRGB) ?? color
        let red = Int((rgb.redComponent * 255).rounded())
        let green = Int((rgb.greenComponent * 255).rounded())
        let blue = Int((rgb.blueComponent * 255).rounded())
        switch format {
        case .hex:
            return String(format: "#%02X%02X%02X", red, green, blue)
        case .rgb:
            return "rgb(\(red), \(green), \(blue))"
        }
    }

    private static func swatch(_ color: NSColor) -> NSImage {
        let image = NSImage(size: NSSize(width: 48, height: 48))
        image.lockFocus()
        color.setFill()
        NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: 48, height: 48), xRadius: 8, yRadius: 8).fill()
        NSColor.black.withAlphaComponent(0.25).setStroke()
        let outline = NSBezierPath(roundedRect: NSRect(x: 0.5, y: 0.5, width: 47, height: 47), xRadius: 8, yRadius: 8)
        outline.lineWidth = 1
        outline.stroke()
        image.unlockFocus()
        return image
    }

    // MARK: Pasteboard

    func copyToPasteboard(_ url: URL, isVideo: Bool) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        if !isVideo, let image = NSImage(contentsOf: url) {
            pasteboard.writeObjects([image])
        } else {
            pasteboard.writeObjects([url as NSURL])
        }
    }

    func copyPath(_ url: URL) {
        copyText(url.path)
    }

    func copyFile(_ url: URL) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects([url as NSURL])
    }

    private func copyText(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    // MARK: Recent captures

    func recentItems(completion: @escaping ([CaptureItem]) -> Void) {
        let captureFolder = settings.captureFolder
        let historyFolder = settings.historyFolder
        let includeRecordings = settings.recentsIncludeRecordings
        let limit = settings.recentCount
        DispatchQueue.global(qos: .userInitiated).async {
            var items = Self.scan(folder: captureFolder, requiresKnownName: true, includeRecordings: includeRecordings)
            if captureFolder.standardizedFileURL.path != historyFolder.standardizedFileURL.path {
                items += Self.scan(folder: historyFolder, requiresKnownName: false, includeRecordings: includeRecordings)
            }
            items.sort { $0.date > $1.date }
            let top = Array(items.prefix(limit))
            DispatchQueue.main.async {
                completion(top)
            }
        }
    }

    private static func scan(folder: URL, requiresKnownName: Bool, includeRecordings: Bool) -> [CaptureItem] {
        let keys: [URLResourceKey] = [.contentModificationDateKey, .isRegularFileKey]
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        var result: [CaptureItem] = []
        for url in urls {
            let ext = url.pathExtension.lowercased()
            let isImage = imageExtensions.contains(ext)
            let isVideo = videoExtensions.contains(ext)
            guard isImage || (isVideo && includeRecordings) else {
                continue
            }
            if requiresKnownName {
                let name = url.lastPathComponent
                let known = namePrefixes.contains { name.hasPrefix($0) }
                guard known else {
                    continue
                }
            }
            let values = try? url.resourceValues(forKeys: Set(keys))
            guard values?.isRegularFile ?? true else {
                continue
            }
            let date = values?.contentModificationDate ?? Date.distantPast
            result.append(CaptureItem(url: url, date: date, isVideo: isVideo))
        }
        return result
    }

    func trash(_ item: CaptureItem, completion: @escaping () -> Void) {
        NSWorkspace.shared.recycle([item.url]) { _, _ in
            DispatchQueue.main.async {
                completion()
            }
        }
    }

    // MARK: Thumbnails

    func thumbnail(for item: CaptureItem, size: CGFloat, completion: @escaping (NSImage?) -> Void) {
        let key = "\(item.url.path)|\(item.date.timeIntervalSince1970)|\(Int(size))" as NSString
        if let cached = thumbnailCache.object(forKey: key) {
            completion(cached)
            return
        }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let image = Self.makeThumbnail(url: item.url, isVideo: item.isVideo, size: size)
            if let image = image {
                self?.thumbnailCache.setObject(image, forKey: key)
            }
            DispatchQueue.main.async {
                completion(image)
            }
        }
    }

    private func thumbnailNow(for url: URL, isVideo: Bool, size: CGFloat) -> NSImage? {
        Self.makeThumbnail(url: url, isVideo: isVideo, size: size)
    }

    private static func makeThumbnail(url: URL, isVideo: Bool, size: CGFloat) -> NSImage? {
        let pixels = size * 2
        if isVideo {
            let asset = AVAsset(url: url)
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: pixels, height: pixels)
            let time = CMTime(seconds: 0.3, preferredTimescale: 600)
            guard let cgImage = try? generator.copyCGImage(at: time, actualTime: nil) else {
                return nil
            }
            return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width / 2, height: cgImage.height / 2))
        }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: pixels
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width / 2, height: cgImage.height / 2))
    }

    // MARK: Files

    private func outputURL(prefix: String, ext: String, inHistory: Bool) -> URL {
        let folder = inHistory ? settings.historyFolder : settings.captureFolder
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let base = "\(prefix) \(formatter.string(from: Date()))"
        var url = folder.appendingPathComponent("\(base).\(ext)")
        var counter = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = folder.appendingPathComponent("\(base) (\(counter)).\(ext)")
            counter += 1
        }
        return url
    }

    private func pruneHistory() {
        let folder = settings.historyFolder
        let keys: [URLResourceKey] = [.contentModificationDateKey]
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        ) else {
            return
        }
        guard urls.count > Self.maxHistoryFiles else {
            return
        }
        let dated = urls.map { url -> (URL, Date) in
            let date = (try? url.resourceValues(forKeys: Set(keys)))?.contentModificationDate ?? Date.distantPast
            return (url, date)
        }
        let oldestFirst = dated.sorted { $0.1 < $1.1 }
        for entry in oldestFirst.prefix(urls.count - Self.maxHistoryFiles) {
            try? FileManager.default.removeItem(at: entry.0)
        }
    }

    private static func fileHasContent(_ url: URL) -> Bool {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attributes[.size] as? NSNumber else {
            return false
        }
        return size.intValue > 0
    }

    /// screencapture counts displays from 1, in the same order as NSScreen.screens.
    private func displayNumber(for view: NSView) -> Int? {
        guard let screen = view.window?.screen,
              let index = NSScreen.screens.firstIndex(of: screen) else {
            return nil
        }
        return index + 1
    }

    func revealFolder() {
        NSWorkspace.shared.open(settings.captureFolder)
    }
}
