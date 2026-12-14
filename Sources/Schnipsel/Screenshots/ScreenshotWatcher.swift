import Foundation

/// Meldet neue Bildschirmfotos, egal in welchem Ordner macOS sie ablegt.
/// Nutzt die Spotlight-Suche des Systems: Sie kennzeichnet Bildschirmfotos ohnehin,
/// und Schnipsel muss dafür weder Ordner überwachen noch regelmäßig nachsehen.
@MainActor
final class ScreenshotWatcher {
    var onScreenshot: ((URL) -> Void)?
    /// `false`, wenn macOS den Zugriff auf den Screenshot-Ordner verweigert.
    var onAccessChange: ((Bool) -> Void)?

    /// Wohin macOS Bildschirmfotos sichert (Standard: Schreibtisch).
    static var folder: URL {
        if let path = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location"), !path.isEmpty {
            return URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
        }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop")
    }

    private var query: NSMetadataQuery?
    private var observers: [NSObjectProtocol] = []
    /// Spotlight meldet eine Datei mitunter mehrfach.
    private var seen = Set<String>()

    var isRunning: Bool { query != nil }

    /// Spotlight zeigt einer App nur Dateien aus Ordnern, die sie lesen darf. Schreibtisch,
    /// Dokumente und Downloads sind geschützt – ohne Freigabe blieben Bildschirmfotos dort unsichtbar.
    /// Deshalb wird der Zugriff zuerst angefragt (macOS fragt nur beim ersten Mal) und die Suche danach neu gestartet.
    func start() {
        startQuery()
        let folder = Self.folder
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let allowed = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) != nil
            DispatchQueue.main.async {
                guard let self, self.query != nil else { return }
                self.onAccessChange?(allowed)
                if allowed {
                    self.stop()
                    self.startQuery()
                }
            }
        }
    }

    private func startQuery() {
        guard query == nil else { return }
        let query = NSMetadataQuery()
        // Nur, was ab jetzt entsteht – ältere Bildschirmfotos bleiben, wo sie sind.
        query.predicate = NSPredicate(format: "kMDItemIsScreenCapture == 1 AND kMDItemFSCreationDate >= %@",
                                      Date() as NSDate)
        query.searchScopes = [NSMetadataQueryLocalComputerScope]
        query.notificationBatchingInterval = 0.5
        for name in [NSNotification.Name.NSMetadataQueryDidUpdate, .NSMetadataQueryDidFinishGathering] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: query, queue: .main) { [weak self] note in
                // Nur die Pfade verlassen den Beobachter, nicht die Mitteilung selbst.
                let paths = Self.paths(in: note)
                MainActor.assumeIsolated { self?.handle(paths) }
            })
        }
        query.start()
        self.query = query
    }

    func stop() {
        query?.stop()
        query = nil
        observers.forEach(NotificationCenter.default.removeObserver)
        observers.removeAll()
    }

    nonisolated private static func paths(in note: Notification) -> [String] {
        let keys = [NSMetadataQueryUpdateAddedItemsKey, NSMetadataQueryUpdateChangedItemsKey]
        return keys.flatMap { note.userInfo?[$0] as? [NSMetadataItem] ?? [] }
            .compactMap { $0.value(forAttribute: NSMetadataItemPathKey) as? String }
            .filter { ["png", "jpg", "jpeg", "heic", "tiff"].contains(($0 as NSString).pathExtension.lowercased()) }
    }

    private func handle(_ paths: [String]) {
        for path in paths where seen.insert(path).inserted {
            onScreenshot?(URL(fileURLWithPath: path))
        }
    }
}
