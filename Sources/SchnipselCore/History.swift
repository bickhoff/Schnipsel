import Foundation

/// Der Verlauf. Es wird nichts automatisch gelöscht.
/// Angezeigt werden Angeheftete zuerst (in der Reihenfolge des Anheftens), dann neueste zuerst.
public struct History: Equatable {
    /// Neueste zuerst, Angeheftete eingeschlossen.
    public private(set) var all: [ClipItem]

    public init(items: [ClipItem] = []) {
        all = items
    }

    /// Reihenfolge für die Anzeige.
    public var items: [ClipItem] {
        let pinned = all.filter(\.isPinned).sorted { ($0.pinnedAt ?? .distantPast) < ($1.pinnedAt ?? .distantPast) }
        return pinned + all.filter { !$0.isPinned }
    }

    /// Fügt oben ein. Ein bereits vorhandener gleicher Inhalt wird ersetzt,
    /// behält aber Anheftung und erkannten Text.
    @discardableResult
    public mutating func add(_ item: ClipItem) -> [ClipItem] {
        var item = item
        let duplicates = all.filter { $0.fingerprint == item.fingerprint }
        if let old = duplicates.first {
            item.pinnedAt = item.pinnedAt ?? old.pinnedAt
            item.ocrText = item.ocrText ?? old.ocrText
            item.locked = item.locked ?? old.locked
        }
        all.removeAll { $0.fingerprint == item.fingerprint }
        all.insert(item, at: 0)
        return duplicates
    }

    @discardableResult
    public mutating func remove(id: ClipItem.ID) -> [ClipItem] {
        let removed = all.filter { $0.id == id }
        all.removeAll { $0.id == id }
        return removed
    }

    public mutating func update(id: ClipItem.ID, _ change: (inout ClipItem) -> Void) {
        guard let index = all.firstIndex(where: { $0.id == id }) else { return }
        change(&all[index])
    }

    public mutating func togglePin(id: ClipItem.ID) {
        guard let index = all.firstIndex(where: { $0.id == id }) else { return }
        all[index].pinnedAt = all[index].isPinned ? nil : Date()
    }

    public mutating func setOCRText(_ text: String, fingerprint: String) {
        for index in all.indices where all[index].fingerprint == fingerprint {
            all[index].ocrText = text
        }
    }

    /// Löscht alles außer den angehefteten Einträgen.
    @discardableResult
    public mutating func clear() -> [ClipItem] {
        let removed = all.filter { !$0.isPinned }
        all.removeAll { !$0.isPinned }
        return removed
    }
}
