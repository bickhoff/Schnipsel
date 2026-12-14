import AppKit
import Observation
import SchnipselCore
import Vision

/// Themen, nach denen Bildschirmfotos sortiert werden.
enum ScreenshotCategory: String, CaseIterable, Codable, Identifiable {
    case code, chat, mail, document, receipt, web, social, design, map, calendar, error, settings, photo, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .code: String(localized: "Code & Terminal")
        case .chat: String(localized: "Chats & Nachrichten")
        case .mail: String(localized: "E-Mails")
        case .document: String(localized: "Dokumente & Notizen")
        case .receipt: String(localized: "Rechnungen & Belege")
        case .web: String(localized: "Websites & Artikel")
        case .social: String(localized: "Social Media")
        case .design: String(localized: "Design & Grafik")
        case .map: String(localized: "Karten & Orte")
        case .calendar: String(localized: "Termine & Kalender")
        case .error: String(localized: "Fehlermeldungen")
        case .settings: String(localized: "Einstellungen & System")
        case .photo: String(localized: "Fotos & Bilder")
        case .other: String(localized: "Sonstiges")
        }
    }

    var symbol: String {
        switch self {
        case .code: "chevron.left.forwardslash.chevron.right"
        case .chat: "bubble.left.and.bubble.right"
        case .mail: "envelope"
        case .document: "doc.text"
        case .receipt: "creditcard"
        case .web: "safari"
        case .social: "person.2"
        case .design: "paintpalette"
        case .map: "map"
        case .calendar: "calendar"
        case .error: "exclamationmark.triangle"
        case .settings: "gearshape"
        case .photo: "photo"
        case .other: "square.grid.2x2"
        }
    }

    var tint: NSColor {
        switch self {
        case .code: .systemIndigo
        case .chat: .systemGreen
        case .mail: .systemBlue
        case .document: .systemGray
        case .receipt: .systemOrange
        case .web: .systemCyan
        case .social: .systemPink
        case .design: .systemPurple
        case .map: .systemTeal
        case .calendar: .systemRed
        case .error: .systemYellow
        case .settings: .systemBrown
        case .photo: .systemMint
        case .other: .tertiaryLabelColor
        }
    }
}

/// Ein Bildschirmfoto mit seiner Analyse.
struct ScreenshotRecord: Codable, Identifiable, Equatable {
    var id: String { path }
    var path: String
    var date: Date
    var modified: Date
    var width = 0
    var height = 0
    var text: String?
    var labels: [String]?
    var category: ScreenshotCategory?
    var title: String?
    var usedIntelligence: Bool?

    var url: URL { URL(fileURLWithPath: path) }
    var isAnalyzed: Bool { category != nil }
    var displayTitle: String { title ?? (url.deletingPathExtension().lastPathComponent) }

    /// Worin die Suche sucht.
    var searchKey: String {
        SearchQuery.fold([title ?? "", text ?? "", (labels ?? []).joined(separator: " "), (labels ?? []).map(ImageLabel.localized).joined(separator: " "), category?.title ?? "",
                          url.lastPathComponent].joined(separator: "\n"))
    }
}

/// Liest Bildschirmfotos aus dem Screenshot-Ordner, analysiert sie im Hintergrund und merkt sich das Ergebnis.
@MainActor
@Observable
final class ScreenshotLibrary {
    /// Neueste zuerst.
    private(set) var records: [ScreenshotRecord] = []
    private(set) var analyzingPath: String?
    private(set) var isScanning = false
    /// Gewählte Kachel und, mit der Leertaste, ihre große Vorschau.
    var selection: String?
    var previewPath: String?
    /// Reihenfolge, in der ← und → durch die Vorschau blättern (so wie gerade angezeigt).
    @ObservationIgnored var previewOrder: [String] = []
    var isPaused = false {
        didSet { if !isPaused { analyzeNext() } }
    }

    @ObservationIgnored private let cacheURL: URL
    @ObservationIgnored private var cache: [String: ScreenshotRecord] = [:]
    @ObservationIgnored private var isWorking = false
    @ObservationIgnored private var pendingSave: DispatchWorkItem?
    @ObservationIgnored private var holdUntil: TimeInterval = 0

    var analyzedCount: Int { records.filter(\.isAnalyzed).count }

    init(directory: URL) {
        cacheURL = directory.appendingPathComponent("screenshots.json")
        if let data = try? Data(contentsOf: cacheURL),
           let saved = try? JSONDecoder().decode([ScreenshotRecord].self, from: data) {
            cache = Dictionary(saved.map { ($0.path, $0) }, uniquingKeysWith: { first, _ in first })
            records = saved.sorted { $0.date > $1.date }
        }
    }

    // MARK: - Ordner einlesen

    func refresh() {
        guard !isScanning else { return }
        isScanning = true
        let folder = ScreenshotWatcher.folder
        let known = cache
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let found = Self.scan(folder, known: known)
            DispatchQueue.main.async {
                guard let self else { return }
                self.records = found.sorted { $0.date > $1.date }
                self.cache = Dictionary(found.map { ($0.path, $0) }, uniquingKeysWith: { first, _ in first })
                self.isScanning = false
                self.scheduleSave()
                self.analyzeNext()
            }
        }
    }

    /// Ein neues Bildschirmfoto (vom Beobachter gemeldet).
    func add(_ url: URL) {
        guard cache[url.path] == nil, let record = Self.record(for: url, known: nil) else { return }
        cache[url.path] = record
        records.insert(record, at: 0)
        analyzeNext()
    }

    nonisolated private static func scan(_ folder: URL, known: [String: ScreenshotRecord]) -> [ScreenshotRecord] {
        let keys: [URLResourceKey] = [.isRegularFileKey, .contentModificationDateKey, .creationDateKey]
        guard let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys,
                                                                          options: [.skipsHiddenFiles]) else { return [] }
        return files.compactMap { record(for: $0, known: known[$0.path]) }
    }

    /// `nil`, wenn die Datei kein Bildschirmfoto ist.
    nonisolated private static func record(for url: URL, known: ScreenshotRecord?) -> ScreenshotRecord? {
        guard ["png", "jpg", "jpeg", "heic", "tiff"].contains(url.pathExtension.lowercased()) else { return nil }
        let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .creationDateKey])
        let modified = values?.contentModificationDate ?? Date.distantPast
        if let known, known.modified == modified { return known }
        let isScreenshot: Bool = {
            if let item = MDItemCreateWithURL(nil, url as CFURL),
               let flag = MDItemCopyAttribute(item, "kMDItemIsScreenCapture" as CFString) as? Bool { return flag }
            let name = url.lastPathComponent.lowercased()
            return name.hasPrefix("bildschirmfoto") || name.hasPrefix("screenshot")
        }()
        guard isScreenshot else { return nil }
        return ScreenshotRecord(path: url.path, date: values?.creationDate ?? modified, modified: modified)
    }

    // MARK: - Analyse

    /// Leertaste: Vorschau der gewählten Kachel öffnen oder schließen.
    func togglePreview() {
        previewPath = previewPath == nil ? selection : nil
    }

    func stepPreview(_ offset: Int) {
        guard let current = previewPath, let index = previewOrder.firstIndex(of: current) else { return }
        let next = index + offset
        guard previewOrder.indices.contains(next) else { return }
        previewPath = previewOrder[next]
        selection = previewOrder[next]
    }

    /// Beim Scrollen kurz innehalten: Texterkennung und Apple Intelligence teilen sich sonst die Grafik mit dem Raster.
    func holdAnalysis() {
        lastScroll = ProcessInfo.processInfo.systemUptime
        holdUntil = lastScroll + 1.2
    }

    @ObservationIgnored private var lastScroll: TimeInterval = 0
    /// Gerade gescrollt: Kacheln reagieren dann nicht auf den Zeiger.
    var isScrolling: Bool { ProcessInfo.processInfo.systemUptime - lastScroll < 0.25 }

    /// Eins nach dem anderen, neueste zuerst, mit niedriger Priorität.
    private func analyzeNext() {
        let wait = holdUntil - ProcessInfo.processInfo.systemUptime
        if wait > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + wait + 0.05) { [weak self] in
                self?.analyzeNext()
            }
            return
        }
        guard !isWorking, !isPaused, let next = records.first(where: { !$0.isAnalyzed }) else { return }
        isWorking = true
        analyzingPath = next.path
        Task.detached(priority: .utility) { [weak self] in
            let result = await Self.analyze(next)
            await self?.finish(result)
        }
    }

    private func finish(_ result: ScreenshotRecord) {
        cache[result.path] = result
        if let index = records.firstIndex(where: { $0.path == result.path }) { records[index] = result }
        analyzingPath = nil
        isWorking = false
        scheduleSave()
        analyzeNext()
    }

    nonisolated private static func analyze(_ record: ScreenshotRecord) async -> ScreenshotRecord {
        var record = record
        guard let source = CGImageSourceCreateWithURL(record.url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            record.category = .other
            return record
        }
        record.width = image.width
        record.height = image.height
        let text = TextRecognizer.recognize(image)
        record.text = text
        record.labels = classify(image)

        let rules = categorize(text: text, labels: record.labels ?? [])
        record.category = rules
        record.title = fallbackTitle(text: text, labels: record.labels ?? [])

        if Intelligence.isAvailable, let suggestion = await askIntelligence(text: text, labels: record.labels ?? []) {
            record.category = suggestion.category ?? rules
            if let title = suggestion.title, !title.isEmpty { record.title = title }
            record.usedIntelligence = true
        }
        return record
    }

    /// Objekterkennung von Vision: was ist auf dem Bild zu sehen?
    nonisolated private static func classify(_ image: CGImage) -> [String] {
        let request = VNClassifyImageRequest()
        guard (try? VNImageRequestHandler(cgImage: image).perform([request])) != nil else { return [] }
        return (request.results ?? [])
            .filter { $0.confidence > 0.3 }
            .sorted { $0.confidence > $1.confidence }
            .prefix(6)
            .map { label($0.identifier) }
    }

    nonisolated private static func label(_ identifier: String) -> String {
        let names = [
            "document": "Dokument", "text": "Text", "screenshot": "Bildschirmfoto", "people": "Menschen",
            "person": "Person", "adult": "Person", "food": "Essen", "outdoor": "Draußen", "indoor": "Drinnen",
            "animal": "Tier", "cat": "Katze", "dog": "Hund", "plant": "Pflanze", "sky": "Himmel", "car": "Auto",
            "building": "Gebäude", "map": "Karte", "chart": "Diagramm", "diagram": "Diagramm", "receipt": "Beleg",
            "computer": "Computer", "electronics": "Technik", "drawing": "Zeichnung", "art": "Kunst",
            "illustrations": "Illustration", "graphic_design": "Grafik", "logo": "Logo", "screen": "Bildschirm",
        ]
        return names[identifier] ?? identifier.replacingOccurrences(of: "_", with: " ").capitalized
    }

    /// Regeln, falls Apple Intelligence fehlt – und als Rückfall.
    nonisolated static func categorize(text: String, labels: [String]) -> ScreenshotCategory {
        let lower = text.lowercased()
        func has(_ words: [String]) -> Int { words.filter(lower.contains).count }
        if has(["error", "fehler", "exception", "failed", "fehlgeschlagen", "warning", "warnung", "traceback"]) >= 2 { return .error }
        if has(["func ", "let ", "import ", "return ", "class ", "def ", "const ", "$ ", "git ", "{", "};", "=>"]) >= 3 { return .code }
        if has(["rechnung", "summe", "mwst", "betrag", "invoice", "total", "€", "iban", "quittung", "beleg"]) >= 2 { return .receipt }
        if has(["von:", "an:", "betreff", "from:", "to:", "subject", "cc:", "antworten"]) >= 2 { return .mail }
        if has(["gestern", "heute", "gelesen", "zugestellt", "online", "tippt", "imessage", "whatsapp"]) >= 2 { return .chat }
        if has(["gefällt", "follower", "likes", "retweet", "story", "kommentare", "instagram", "posts"]) >= 2 { return .social }
        if has(["https://", "www.", ".com", ".de", "cookies", "anmelden", "suchen", "menü"]) >= 2 { return .web }
        if has(["montag", "dienstag", "mittwoch", "donnerstag", "freitag", "termin", "kalender", "uhr"]) >= 3 { return .calendar }
        if has(["route", "km", "min", "anfahrt", "karten", "straße"]) >= 3 || labels.contains("Karte") { return .map }
        if has(["einstellungen", "systemeinstellungen", "allgemein", "datenschutz", "settings"]) >= 1 { return .settings }
        if text.count > 200 { return .document }
        if labels.contains(where: { ["Menschen", "Person", "Tier", "Draußen", "Essen", "Pflanze", "Himmel"].contains($0) }) { return .photo }
        if labels.contains(where: { ["Grafik", "Illustration", "Zeichnung", "Kunst", "Logo"].contains($0) }) { return .design }
        return text.count > 40 ? .document : .other
    }

    nonisolated private static func fallbackTitle(text: String, labels: [String]) -> String? {
        let line = text.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            .first { $0.count >= 4 && $0.count <= 60 && $0.contains(where: \.isLetter) }
        return line ?? labels.first
    }

    nonisolated private static func askIntelligence(text: String, labels: [String]) async
        -> (category: ScreenshotCategory?, title: String?)? {
        let categories = ScreenshotCategory.allCases.map(\.rawValue).joined(separator: ", ")
        let prompt = """
            Ordne ein Bildschirmfoto einer Kategorie zu und gib ihm einen kurzen, sprechenden Titel.
            Kategorien: \(categories)
            Erkannte Bildinhalte: \(labels.isEmpty ? "keine" : labels.joined(separator: ", "))
            Erkannter Text (Auszug):
            \(text.prefix(1200))

            Antworte in genau zwei Zeilen:
            Kategorie: <eine der Kategorien>
            Titel: <höchstens 6 Wörter auf \(AppLanguage.name)>
            """
        guard let answer = try? await Intelligence.ask(prompt) else { return nil }
        var category: ScreenshotCategory?
        var title: String?
        for line in answer.split(separator: "\n") {
            let parts = line.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count == 2 else { continue }
            if parts[0].lowercased().filter(\.isLetter).hasPrefix("kategorie") {
                // Das Modell antwortet mal „code“, mal „<code>“ oder „**code**“.
                let cleaned = parts[1].lowercased().filter { $0.isLetter }
                category = ScreenshotCategory(rawValue: cleaned)
            } else if parts[0].lowercased().filter(\.isLetter).hasPrefix("titel") {
                title = parts[1].trimmingCharacters(in: CharacterSet(charactersIn: "\"„“<>*"))
            }
        }
        return (category, title.map { String($0.prefix(60)) })
    }

    // MARK: - Aktionen

    func copyImage(_ record: ScreenshotRecord) {
        guard let image = NSImage(contentsOf: record.url) else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([image])
    }

    func copyText(_ record: ScreenshotRecord) {
        guard let text = record.text, !text.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    func reveal(_ record: ScreenshotRecord) {
        NSWorkspace.shared.activateFileViewerSelecting([record.url])
    }

    func open(_ record: ScreenshotRecord) {
        NSWorkspace.shared.open(record.url)
    }

    /// In den Papierkorb – lässt sich im Finder zurücklegen.
    func moveToTrash(_ record: ScreenshotRecord) {
        NSWorkspace.shared.recycle([record.url]) { [weak self] _, error in
            guard error == nil else { return }
            Task { @MainActor in
                self?.records.removeAll { $0.path == record.path }
                self?.cache[record.path] = nil
                self?.scheduleSave()
            }
        }
    }

    /// Neu analysieren, etwa nachdem Apple Intelligence eingeschaltet wurde.
    func reanalyzeAll() {
        for index in records.indices {
            records[index].category = nil
            records[index].title = nil
        }
        cache = Dictionary(records.map { ($0.path, $0) }, uniquingKeysWith: { first, _ in first })
        analyzeNext()
    }

    // MARK: - Speichern

    private func scheduleSave() {
        pendingSave?.cancel()
        let snapshot = Array(cache.values)
        let url = cacheURL
        // @Sendable: läuft im Hintergrund, darf also nicht die Isolation des MainActor erben.
        let work = DispatchWorkItem { @Sendable in
            guard let data = try? JSONEncoder().encode(snapshot) else { return }
            try? data.write(to: url, options: .atomic)
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        }
        pendingSave = work
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 2, execute: work)
    }

    func flush() {
        pendingSave?.perform()
    }
}
