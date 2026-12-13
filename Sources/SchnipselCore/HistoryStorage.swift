import Foundation

/// Lokale Ablage: `history.json` plus ein Ordner für Bilddaten. Nur für den eigenen Benutzer lesbar.
public struct HistoryStorage: Sendable {
    public let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    private var indexURL: URL { directory.appendingPathComponent("history.json") }
    private var blobDirectory: URL { directory.appendingPathComponent("blobs", isDirectory: true) }

    public func blobURL(_ name: String) -> URL {
        blobDirectory.appendingPathComponent(name)
    }

    public func load() -> [ClipItem] {
        guard let data = try? Data(contentsOf: indexURL) else { return [] }
        return (try? JSONDecoder().decode([ClipItem].self, from: data)) ?? []
    }

    public func save(_ items: [ClipItem]) {
        guard let data = try? JSONEncoder().encode(items) else { return }
        write(data, to: indexURL)
    }

    /// Belegter Speicher für Verlauf und Bilder.
    public func diskUsage() -> Int64 {
        guard let files = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: [.totalFileAllocatedSizeKey]) else {
            return 0
        }
        var total: Int64 = 0
        for case let url as URL in files {
            total += Int64((try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey]).totalFileAllocatedSize) ?? 0)
        }
        return total
    }

    public func deleteIndex() {
        try? FileManager.default.removeItem(at: indexURL)
    }

    public func writeBlob(_ data: Data, name: String) {
        write(data, to: blobURL(name))
    }

    /// Löscht alle Bilddaten, auf die kein Eintrag mehr verweist.
    public func pruneBlobs(keeping items: [ClipItem]) {
        let used = Set(items.compactMap(\.blobName) + items.compactMap(\.formattingName))
        let files = (try? FileManager.default.contentsOfDirectory(atPath: blobDirectory.path)) ?? []
        for name in files where !used.contains(name) {
            try? FileManager.default.removeItem(at: blobURL(name))
        }
    }

    private func write(_ data: Data, to url: URL) {
        let manager = FileManager.default
        for folder in [directory, blobDirectory] where !manager.fileExists(atPath: folder.path) {
            try? manager.createDirectory(at: folder, withIntermediateDirectories: true,
                                         attributes: [.posixPermissions: 0o700])
        }
        do {
            try data.write(to: url, options: .atomic)
            try manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        } catch {
            NSLog("Schnipsel: Speichern fehlgeschlagen: %@", error.localizedDescription)
        }
    }
}
