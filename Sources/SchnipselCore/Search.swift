import Foundation

/// Suche ohne Rücksicht auf Groß-/Kleinschreibung und Akzente. Alle Wörter müssen vorkommen.
public struct SearchQuery: Equatable, Sendable {
    /// Gefaltete Suchwörter.
    public let tokens: [String]

    public init(_ text: String) {
        tokens = text.split(whereSeparator: \.isWhitespace)
            .map { SearchQuery.fold(String($0)) }
            .filter { !$0.isEmpty }
    }

    public var isEmpty: Bool { tokens.isEmpty }

    public static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "de_DE"))
    }

    /// Worin gesucht wird: Inhalt, erkannter Text, Dateinamen und die Quell-App.
    public static func key(for item: ClipItem) -> String {
        // Gesperrtes ist nur über die App auffindbar, nie über den Inhalt.
        if item.isLocked { return fold(item.sourceApp ?? "") }
        var parts = [String(item.text.prefix(3000))]
        if let ocr = item.ocrText { parts.append(String(ocr.prefix(2000))) }
        parts += item.filePaths.map { ($0 as NSString).lastPathComponent }
        if let app = item.sourceApp { parts.append(app) }
        return fold(parts.joined(separator: "\n"))
    }

    public func matches(key: String) -> Bool {
        tokens.allSatisfy(key.contains)
    }

    /// Ein Ausschnitt rund um den ersten Treffer, mit allen Trefferstellen darin.
    public func excerpt(of text: String, length: Int = 90) -> (text: String, highlights: [Range<String.Index>])? {
        guard !tokens.isEmpty else { return nil }
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        let flat = text.prefix(ClipItem.indexTextLength)
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        let firstMatch = tokens
            .compactMap { flat.range(of: $0, options: options) }
            .min { $0.lowerBound < $1.lowerBound }
        guard let firstMatch else { return nil }

        let lead = flat.distance(from: flat.startIndex, to: firstMatch.lowerBound)
        let start = flat.index(firstMatch.lowerBound, offsetBy: -min(lead, 24))
        var snippet = String(flat[start...].prefix(length))
        if start > flat.startIndex { snippet = "…" + snippet }

        var highlights: [Range<String.Index>] = []
        for token in tokens {
            var remaining = snippet.startIndex..<snippet.endIndex
            while let found = snippet.range(of: token, options: options, range: remaining) {
                highlights.append(found)
                remaining = found.upperBound..<snippet.endIndex
            }
        }
        return (snippet, highlights)
    }
}
