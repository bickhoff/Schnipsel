import AppKit
import Observation
import SchnipselCore

/// Zählt Kopieren und Einfügen für den Rückblick. Alles bleibt in `usage.json` auf diesem Mac.
@MainActor
@Observable
final class UsageStore {
    private(set) var events: [UsageEvent]
    @ObservationIgnored private let log: UsageLog
    @ObservationIgnored private let queue = DispatchQueue(label: "schnipsel.usage", qos: .utility)
    @ObservationIgnored private var pendingSave: DispatchWorkItem?
    @ObservationIgnored var isEnabled = true

    init(directory: URL, seed: [ClipItem]) {
        log = UsageLog(directory: directory)
        var loaded = log.load()
        // Beim ersten Mal aus dem vorhandenen Verlauf vorbefüllen, damit der Rückblick nicht leer ist.
        if loaded.isEmpty {
            loaded = seed.filter { !$0.isSecret }.map {
                UsageEvent(action: .copy, date: $0.date, kind: $0.kind, app: $0.sourceApp, bundleID: $0.sourceBundleID,
                           characters: $0.characterCount)
            }.sorted { $0.date < $1.date }
        }
        events = loaded
    }

    func logCopy(_ item: ClipItem) {
        record(UsageEvent(action: .copy, kind: item.kind, app: item.sourceApp, bundleID: item.sourceBundleID,
                          characters: item.characterCount))
    }

    func logPaste(_ item: ClipItem, characters: Int) {
        let target = NSWorkspace.shared.frontmostApplication
        let private_ = item.isLocked || item.oneTimeCode != nil
        record(UsageEvent(action: .paste, kind: item.kind, app: target?.localizedName, bundleID: target?.bundleIdentifier,
                          characters: characters, fingerprint: private_ ? nil : item.fingerprint,
                          preview: private_ ? nil : String(item.preview.prefix(80))))
    }

    func insights(days: Int?) -> Insights {
        Insights(events: events, days: days)
    }

    func reset() {
        events = []
        queue.async { @Sendable [log] in log.delete() }
    }

    /// Nur für Vorführung und Standbilder.
    func replace(with events: [UsageEvent]) {
        self.events = events
    }

    private func record(_ event: UsageEvent) {
        guard isEnabled else { return }
        events.append(event)
        if events.count > UsageLog.limit { events.removeFirst(events.count - UsageLog.limit) }
        // Sammeln und höchstens alle paar Sekunden schreiben.
        // @Sendable, sonst erbt der Block die Isolation des MainActor und
        // Swift 6 bricht ab, wenn er auf der eigenen Warteschlange läuft.
        pendingSave?.cancel()
        let snapshot = events
        let work = DispatchWorkItem { @Sendable [log] in log.save(snapshot) }
        pendingSave = work
        queue.asyncAfter(deadline: .now() + 3, execute: work)
    }

    func flush() {
        guard let pendingSave else { return }
        pendingSave.cancel()
        let snapshot = events
        queue.sync { @Sendable [log] in log.save(snapshot) }
    }
}
