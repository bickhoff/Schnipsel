import Foundation

/// Ein Kopier- oder Einfügevorgang, nur für den Rückblick. Bleibt auf dem Mac.
public struct UsageEvent: Codable, Equatable, Sendable {
    public enum Action: String, Codable, Sendable { case copy, paste }

    public var action: Action
    public var date: Date
    public var kind: ClipKind
    public var app: String?
    public var bundleID: String?
    public var characters: Int
    /// Für „Lieblingsschnipsel“; bei Geheimem leer.
    public var fingerprint: String?
    public var preview: String?

    public init(action: Action, date: Date = Date(), kind: ClipKind, app: String?, bundleID: String?,
                characters: Int, fingerprint: String? = nil, preview: String? = nil) {
        self.action = action
        self.date = date
        self.kind = kind
        self.app = app
        self.bundleID = bundleID
        self.characters = characters
        self.fingerprint = fingerprint
        self.preview = preview
    }
}

/// Gesammelte Erkenntnisse für einen Zeitraum.
public struct Insights: Equatable, Sendable {
    public struct AppCount: Equatable, Sendable, Identifiable {
        public var id: String { name }
        public let name: String
        public let bundleID: String?
        public let count: Int
    }

    public struct Day: Equatable, Sendable, Identifiable {
        public var id: Date { date }
        public let date: Date
        public let copies: Int
        public let pastes: Int
    }

    public var copies = 0
    public var pastes = 0
    public var previousCopies = 0
    public var pastedCharacters = 0
    /// Geschätzte gesparte Tippzeit in Minuten (40 Wörter pro Minute).
    public var savedMinutes: Double = 0
    public var streak = 0
    public var days: [Day] = []
    public var hours: [Int] = Array(repeating: 0, count: 24)
    public var kinds: [ClipKind: Int] = [:]
    public var sources: [AppCount] = []
    public var targets: [AppCount] = []
    public var favorite: (preview: String, count: Int)?

    public static func == (lhs: Insights, rhs: Insights) -> Bool {
        lhs.copies == rhs.copies && lhs.pastes == rhs.pastes && lhs.days == rhs.days && lhs.hours == rhs.hours
            && lhs.kinds == rhs.kinds && lhs.sources == rhs.sources && lhs.streak == rhs.streak
            && lhs.favorite?.preview == rhs.favorite?.preview && lhs.favorite?.count == rhs.favorite?.count
    }

    /// `days`: Länge des Zeitraums; `nil` für alles.
    public init(events: [UsageEvent], days span: Int?, now: Date = Date(), calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: now)
        let start = span.flatMap { calendar.date(byAdding: .day, value: -($0 - 1), to: today) }
            ?? events.map(\.date).min().map { calendar.startOfDay(for: $0) } ?? today
        let inRange = events.filter { $0.date >= start && $0.date <= now }

        copies = inRange.filter { $0.action == .copy }.count
        pastes = inRange.filter { $0.action == .paste }.count
        if let span, let previousStart = calendar.date(byAdding: .day, value: -span, to: start) {
            previousCopies = events.filter { $0.action == .copy && $0.date >= previousStart && $0.date < start }.count
        }
        pastedCharacters = inRange.filter { $0.action == .paste }.map(\.characters).reduce(0, +)
        savedMinutes = Double(pastedCharacters) / 200

        // Aktivität je Tag (höchstens die letzten 60 Tage zeichnen).
        let dayCount = min(60, max(1, (calendar.dateComponents([.day], from: start, to: today).day ?? 0) + 1))
        let grouped = Dictionary(grouping: inRange) { calendar.startOfDay(for: $0.date) }
        days = (0..<dayCount).reversed().compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let events = grouped[date] ?? []
            return Day(date: date, copies: events.filter { $0.action == .copy }.count,
                       pastes: events.filter { $0.action == .paste }.count)
        }

        for event in inRange { hours[calendar.component(.hour, from: event.date)] += 1 }
        for event in inRange where event.action == .copy { kinds[event.kind, default: 0] += 1 }

        func ranking(_ action: UsageEvent.Action) -> [AppCount] {
            let named = inRange.filter { $0.action == action && $0.app != nil }
            return Dictionary(grouping: named) { $0.app ?? "" }
                .map { AppCount(name: $0.key, bundleID: $0.value.first?.bundleID, count: $0.value.count) }
                .sorted { ($0.count, $1.name) > ($1.count, $0.name) }
                .prefix(5).map { $0 }
        }
        sources = ranking(.copy)
        targets = ranking(.paste)

        let pasted = inRange.filter { $0.action == .paste && $0.fingerprint != nil && $0.preview?.isEmpty == false }
        if let best = Dictionary(grouping: pasted, by: { $0.fingerprint ?? "" }).max(by: { $0.value.count < $1.value.count }),
           best.value.count > 1 {
            favorite = (best.value.last?.preview ?? "", best.value.count)
        }

        // Tage in Folge mit Aktivität, bis heute (oder gestern).
        let active = Set(events.map { calendar.startOfDay(for: $0.date) })
        var day: Date? = active.contains(today) ? today : calendar.date(byAdding: .day, value: -1, to: today)
        while let current = day, active.contains(current) {
            streak += 1
            day = calendar.date(byAdding: .day, value: -1, to: current)
        }
    }

    public var busiestHour: Int? {
        guard let peak = hours.max(), peak > 0 else { return nil }
        return hours.firstIndex(of: peak)
    }
}

/// Speichert Ereignisse als `usage.json`, höchstens die letzten 20 000.
public struct UsageLog: Sendable {
    public static let limit = 20_000
    public let url: URL

    public init(directory: URL) {
        url = directory.appendingPathComponent("usage.json")
    }

    public func load() -> [UsageEvent] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([UsageEvent].self, from: data)) ?? []
    }

    public func save(_ events: [UsageEvent]) {
        guard let data = try? JSONEncoder().encode(Array(events.suffix(Self.limit))) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o700])
        try? data.write(to: url, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    public func delete() {
        try? FileManager.default.removeItem(at: url)
    }
}
