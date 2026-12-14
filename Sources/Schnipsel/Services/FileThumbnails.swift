import AppKit
@preconcurrency import QuickLookThumbnailing

/// Vorschaubilder für kopierte Dateien, erzeugt von Quick Look wie im Finder:
/// erste Seite eines PDFs, Bilder, Office-Dokumente, Videos und vieles mehr.
@MainActor
enum FileThumbnails {
    private static let cache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 40
        return cache
    }()

    static func make(path: String, size: CGSize, scale: CGFloat) async -> NSImage? {
        let key = "\(Int(size.width))x\(Int(size.height))@\(scale):\(path)" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        guard FileManager.default.fileExists(atPath: path) else { return nil }
        let request = QLThumbnailGenerator.Request(fileAt: URL(fileURLWithPath: path), size: size, scale: scale,
                                                   representationTypes: .thumbnail)
        guard let representation = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request) else {
            return nil
        }
        let image = representation.nsImage
        cache.setObject(image, forKey: key)
        return image
    }

    /// Nur für Standbilder (`--snapshot`): wartet, bis Quick Look fertig ist.
    static func makeNow(path: String, size: CGSize, scale: CGFloat) -> NSImage? {
        guard FileManager.default.fileExists(atPath: path) else { return nil }
        let request = QLThumbnailGenerator.Request(fileAt: URL(fileURLWithPath: path), size: size, scale: scale,
                                                   representationTypes: .thumbnail)
        let done = DispatchSemaphore(value: 0)
        nonisolated(unsafe) var result: NSImage?
        QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { representation, _ in
            result = representation?.nsImage
            done.signal()
        }
        _ = done.wait(timeout: .now() + 5)
        return result
    }
}
