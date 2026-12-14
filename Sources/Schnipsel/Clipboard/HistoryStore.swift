import AppKit
import Observation
import SchnipselCore

/// Beobachtbarer Verlauf für die Oberfläche, inklusive Speichern und Suche.
@MainActor
@Observable
final class HistoryStore {
    /// Angeheftete zuerst, dann neueste zuerst. Nichts wird automatisch gelöscht.
    private(set) var items: [ClipItem] = []
    /// Bilder (Fingerabdrücke), deren Text gerade erkannt wird.
    private(set) var recognizing: Set<String> = []

    @ObservationIgnored var onChange: (() -> Void)?
    @ObservationIgnored let storage: HistoryStorage
    @ObservationIgnored private var history: History
    @ObservationIgnored private var persists: Bool
    @ObservationIgnored private let saveQueue = DispatchQueue(label: "schnipsel.save", qos: .utility)
    /// Vorberechnete, gefaltete Suchtexte.
    @ObservationIgnored private var searchKeys: [ClipItem.ID: String] = [:]
    /// Zeilenlagen für die Vorschau, nur im Speicher.
    @ObservationIgnored private var lineCache: [String: [RecognizedLine]] = [:]

    init(storage: HistoryStorage, persists: Bool) {
        self.storage = storage
        self.persists = persists
        history = History(items: persists ? storage.load() : [])
        items = history.items
        if !persists { storage.deleteIndex() }
        let all = history.all
        saveQueue.async { storage.pruneBlobs(keeping: all) }
    }

    var itemsMissingText: [ClipItem] {
        history.all.filter { $0.kind == .image && $0.ocrText == nil }
    }

    func blobURL(for item: ClipItem) -> URL? {
        item.blobName.map(storage.blobURL)
    }

    /// Voller Text. Mit `limit` wird bei langen Einträgen nur der Anfang gelesen.
    func fullText(of item: ClipItem, limit: Int? = nil) -> String {
        guard let limit, item.kind != .image, let url = blobURL(for: item),
              let handle = try? FileHandle(forReadingFrom: url) else {
            return item.fullText(blobURL: blobURL(for: item))
        }
        defer { try? handle.close() }
        return String(decoding: (try? handle.read(upToCount: limit)) ?? Data(), as: UTF8.self)
    }

    /// Was die große Vorschau zeigt.
    func previewContent(for item: ClipItem) -> (text: String, image: NSImage?) {
        if item.kind == .image {
            return (item.ocrText ?? "", blobURL(for: item).flatMap { NSImage(contentsOf: $0) })
        }
        return (String(fullText(of: item, limit: 80_000).prefix(20_000)), nil)
    }

    /// Gespeicherte Formatierung des Eintrags, falls vorhanden.
    func formattingURL(for item: ClipItem) -> URL? {
        item.formattingName.map(storage.blobURL)
    }

    func add(_ item: ClipItem, blob: Data?, formatting: Data? = nil) {
        if let blob, let name = item.blobName {
            saveQueue.async { [storage] in storage.writeBlob(blob, name: name) }
        }
        if let formatting, let name = item.formattingName {
            saveQueue.async { [storage] in storage.writeBlob(formatting, name: name) }
        }
        history.add(item)
        commit()
    }

    func remove(id: ClipItem.ID) {
        forgetSecrets(history.remove(id: id))
        searchKeys[id] = nil
        commit()
    }

    func setLocked(id: ClipItem.ID, _ locked: Bool) {
        history.update(id: id) { $0.locked = locked ? true : nil }
        searchKeys[id] = nil
        commit()
    }

    /// Verfallene Einmalcodes entfernen; liefert den nächsten Ablaufzeitpunkt.
    @discardableResult
    func removeExpired(now: Date = Date()) -> Date? {
        let expired = history.all.filter { ($0.expiresAt ?? .distantFuture) <= now }
        if !expired.isEmpty {
            for item in expired { history.remove(id: item.id) }
            commit()
        }
        return history.all.compactMap(\.expiresAt).min()
    }

    /// Passwörter gehören zum Eintrag: wird er gelöscht, verschwindet auch das Passwort aus dem Schlüsselbund.
    private func forgetSecrets(_ removed: [ClipItem]) {
        for item in removed where item.isSecret && !history.all.contains(where: { $0.fingerprint == item.fingerprint }) {
            SecretStore.delete(item.fingerprint)
        }
    }

    func togglePin(id: ClipItem.ID) {
        history.togglePin(id: id)
        commit()
    }

    /// Löscht alles außer den angehefteten Einträgen.
    func clear() {
        forgetSecrets(history.clear())
        searchKeys = [:]
        commit()
    }

    func setRecognizing(_ fingerprint: String, _ active: Bool) {
        if active { recognizing.insert(fingerprint) } else { recognizing.remove(fingerprint) }
    }

    /// Erkannte Zeilen samt Lage im Bild, für die Scan-Animation der Vorschau.
    func textLines(for item: ClipItem, _ completion: @escaping @MainActor ([RecognizedLine]) -> Void) {
        if let cached = lineCache[item.fingerprint] { return completion(cached) }
        guard item.recognizedText != nil, let url = blobURL(for: item) else { return completion([]) }
        let fingerprint = item.fingerprint
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let lines = TextRecognizer.recognizeLines(imageAt: url)
            Task { @MainActor in
                self?.lineCache[fingerprint] = lines
                completion(lines)
            }
        }
    }

    func cachedTextLines(for item: ClipItem) -> [RecognizedLine]? {
        lineCache[item.fingerprint]
    }

    func setOCRText(_ text: String, fingerprint: String) {
        history.setOCRText(text, fingerprint: fingerprint)
        for item in history.all where item.fingerprint == fingerprint {
            searchKeys[item.id] = nil
        }
        commit()
    }

    func setPersists(_ value: Bool) {
        persists = value
        commit()
    }

    func filtered(_ query: SearchQuery) -> [ClipItem] {
        guard !query.isEmpty else { return items }
        return items.filter { query.matches(key: searchKey(for: $0)) }
    }

    /// Für Ziehen & Ablegen: Bilder und Dateien als Datei, alles andere als reiner Text.
    func dragProvider(for item: ClipItem) -> NSItemProvider {
        switch item.kind {
        case .image:
            if let url = blobURL(for: item), let provider = NSItemProvider(contentsOf: url) {
                provider.suggestedName = String(localized: "Schnipsel-Bild")
                return provider
            }
        case .files:
            if let path = item.filePaths.first, let provider = NSItemProvider(contentsOf: URL(fileURLWithPath: path)) {
                return provider
            }
        default:
            break
        }
        return NSItemProvider(object: fullText(of: item) as NSString)
    }

    func diskUsage(_ completion: @escaping @MainActor (Int64) -> Void) {
        saveQueue.async { [storage] in
            let bytes = storage.diskUsage()
            Task { @MainActor in completion(bytes) }
        }
    }

    /// Vor dem Beenden: ausstehende Schreibvorgänge abschließen.
    func flush() {
        saveQueue.sync {}
        if !persists { storage.pruneBlobs(keeping: []) }
    }

    private func searchKey(for item: ClipItem) -> String {
        if let key = searchKeys[item.id] { return key }
        let key = SearchQuery.key(for: item)
        searchKeys[item.id] = key
        return key
    }

    private func commit() {
        items = history.items
        let all = history.all
        let persists = persists
        saveQueue.async { [storage] in
            persists ? storage.save(all) : storage.deleteIndex()
            storage.pruneBlobs(keeping: all)
        }
        onChange?()
    }
}
