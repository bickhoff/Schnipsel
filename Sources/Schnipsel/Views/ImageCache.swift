import AppKit
import ImageIO

/// Kleine Vorschaubilder und Icons, nur bei Bedarf erzeugt und vom System wieder freigebbar.
@MainActor
enum ImageCache {
    private static let cache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 120
        return cache
    }()

    static func thumbnail(at url: URL, maxPixel: Int = 160) -> NSImage? {
        cached("thumb\(maxPixel):" + url.path) {
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixel,
            ]
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
            else { return nil }
            return NSImage(cgImage: image, size: NSSize(width: image.width / 2, height: image.height / 2))
        }
    }

    static func appIcon(bundleID: String) -> NSImage? {
        cached("app:" + bundleID) {
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
                .map { NSWorkspace.shared.icon(forFile: $0.path) }
        }
    }

    static func fileIcon(path: String) -> NSImage? {
        cached("file:" + path) { NSWorkspace.shared.icon(forFile: path) }
    }

    private static func cached(_ key: String, make: () -> NSImage?) -> NSImage? {
        if let image = cache.object(forKey: key as NSString) { return image }
        guard let image = make() else { return nil }
        cache.setObject(image, forKey: key as NSString)
        return image
    }
}
