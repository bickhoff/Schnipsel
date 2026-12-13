import Foundation

/// Meldet neue Bildschirmfotos, egal in welchem Ordner macOS sie ablegt.
/// Nutzt die Spotlight-Suche des Systems: Sie kennzeichnet Bildschirmfotos ohnehin,
/// und Schnipsel muss dafür weder Ordner überwachen noch regelmäßig nachsehen.
@MainActor
final class ScreenshotWatcher {
    var onScreenshot: ((URL) -> Void)?

    private var query: NSMetadataQuery?
    private var observers: [NSObjectProtocol] = []
    /// Spotlight meldet eine Datei mitunter mehrfach.
    private var seen = Set<String>()

    var isRunning: Bool { query != nil }

    func start() {
        guard query == nil else { return }
        let query = NSMetadataQuery()
        // Nur, was ab jetzt entsteht – ältere Bildschirmfotos bleiben, wo sie sind.
        query.predicate = NSPredicate(format: "kMDItemIsScreenCapture == 1 AND kMDItemFSCreationDate >= %@",
                                      Date() as NSDate)
        query.searchScopes = [NSMetadataQueryLocalComputerScope]
        query.notificationBatchingInterval = 0.5
        for name in [NSNotification.Name.NSMetadataQueryDidUpdate, .NSMetadataQueryDidFinishGathering] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: query, queue: .main) { [weak self] note in
                MainActor.assumeIsolated { self?.handle(note) }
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

    private func handle(_ note: Notification) {
        let keys = [NSMetadataQueryUpdateAddedItemsKey, NSMetadataQueryUpdateChangedItemsKey]
        let items = keys.flatMap { note.userInfo?[$0] as? [NSMetadataItem] ?? [] }
        for item in items {
            guard let path = item.value(forAttribute: NSMetadataItemPathKey) as? String,
                  ["png", "jpg", "jpeg", "heic", "tiff"].contains((path as NSString).pathExtension.lowercased()),
                  seen.insert(path).inserted else { continue }
            onScreenshot?(URL(fileURLWithPath: path))
        }
    }
}
