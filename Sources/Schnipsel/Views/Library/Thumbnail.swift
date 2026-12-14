import AppKit
import CryptoKit
import SwiftUI

/// Lädt Vorschaubilder im Hintergrund, damit das Raster flüssig scrollt. Füllt den Rahmen und wird zugeschnitten.
struct Thumbnail: View {
    let url: URL
    let maxPixel: Int

    @State private var image: NSImage?
    @Environment(\.isSnapshot) private var isSnapshot

    var body: some View {
        GeometryReader { geometry in
            if let shown = image ?? (isSnapshot ? ThumbnailLoader.render(url, maxPixel).map(ThumbnailLoader.wrap) : nil) {
                Image(nsImage: shown)
                    .resizable()
                    .scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height, alignment: .top)
                    .clipped()
                    .transition(.opacity)
            }
        }
        .task(id: url) {
            if let cached = ThumbnailLoader.cached(url, maxPixel) { image = cached; return }
            // Kurz warten: Bei schnellem Scrollen ist die Kachel oft schon wieder weg.
            try? await Task.sleep(for: .milliseconds(60))
            guard !Task.isCancelled, let loaded = await ThumbnailLoader.load(url, maxPixel), !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) { image = loaded }
        }
    }
}

/// Vorschaubilder: im Speicher, auf der Platte (Caches) und höchstens vier gleichzeitig erzeugt.
/// Bildschirmfotos sind große PNGs; einmal verkleinert lädt die JPEG-Kopie in wenigen Millisekunden.
enum ThumbnailLoader {
    /// NSCache ist threadsicher; Vorschaubilder werden aus Hintergrund-Operationen abgelegt.
    nonisolated(unsafe) private static let memory: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.totalCostLimit = 160 * 1024 * 1024
        return cache
    }()

    private static let queue: OperationQueue = {
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 4
        queue.qualityOfService = .userInitiated
        return queue
    }()

    private static let folder: URL = {
        let folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("app.schnipsel.mac/Vorschaubilder", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }()

    private static func key(_ url: URL, _ maxPixel: Int) -> NSString { "\(maxPixel):\(url.path)" as NSString }

    @MainActor
    static func cached(_ url: URL, _ maxPixel: Int) -> NSImage? { memory.object(forKey: key(url, maxPixel)) }

    static func load(_ url: URL, _ maxPixel: Int) async -> NSImage? {
        let image: CGImage? = await withCheckedContinuation { continuation in
            queue.addOperation { continuation.resume(returning: diskCached(url, maxPixel) ?? render(url, maxPixel)) }
        }
        guard let image else { return nil }
        let wrapped = wrap(image)
        memory.setObject(wrapped, forKey: key(url, maxPixel), cost: image.width * image.height * 4)
        return wrapped
    }

    static func wrap(_ image: CGImage) -> NSImage { NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height)) }

    /// Aus dem Original verkleinert und gleich dekodiert, damit das Zeichnen den Hauptthread nicht aufhält.
    static func render(_ url: URL, _ maxPixel: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        if maxPixel <= 800 { store(image, at: diskURL(url, maxPixel)) }
        return image
    }

    private static func diskURL(_ url: URL, _ maxPixel: Int) -> URL? {
        guard let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate else { return nil }
        let name = "\(url.path)|\(modified.timeIntervalSince1970)|\(maxPixel)"
        let digest = SHA256.hash(data: Data(name.utf8)).prefix(12).map { String(format: "%02x", $0) }.joined()
        return folder.appendingPathComponent(digest + ".jpg")
    }

    private static func diskCached(_ url: URL, _ maxPixel: Int) -> CGImage? {
        guard maxPixel <= 800, let file = diskURL(url, maxPixel),
              let source = CGImageSourceCreateWithURL(file as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    }

    private static func store(_ image: CGImage, at url: URL?) {
        guard let url, let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.jpeg" as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.82] as CFDictionary)
        CGImageDestinationFinalize(destination)
    }
}
