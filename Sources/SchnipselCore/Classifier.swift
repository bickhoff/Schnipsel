import Foundation

/// Leichtgewichtige Erkennung für Icons und Darstellung.
public enum Classifier {
    public static func classify(_ text: String) -> ClipKind {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if hexColor(trimmed) != nil { return .color }
        if isLink(trimmed) { return .link }
        if looksLikeCode(trimmed) { return .code }
        return .text
    }

    /// Versteht `#RGB`, `#RRGGBB` und `#RRGGBBAA`.
    public static func hexColor(_ text: String) -> (red: Double, green: Double, blue: Double, alpha: Double)? {
        guard text.first == "#" else { return nil }
        var hex = String(text.dropFirst().prefix(9))
        guard [3, 6, 8].contains(hex.count), text.utf8.count == hex.utf8.count + 1,
              hex.allSatisfy(\.isHexDigit) else { return nil }
        if hex.count == 3 { hex = hex.map { "\($0)\($0)" }.joined() }
        if hex.count == 6 { hex += "FF" }
        guard let value = UInt64(hex, radix: 16) else { return nil }
        return (
            Double((value >> 24) & 0xFF) / 255,
            Double((value >> 16) & 0xFF) / 255,
            Double((value >> 8) & 0xFF) / 255,
            Double(value & 0xFF) / 255
        )
    }

    static func isLink(_ text: String) -> Bool {
        guard text.utf8.count < 4096, !text.contains(where: \.isWhitespace),
              let url = URL(string: text), let scheme = url.scheme?.lowercased() else { return false }
        if scheme == "mailto" { return true }
        return ["http", "https", "ftp"].contains(scheme) && url.host?.isEmpty == false
    }

    static func looksLikeCode(_ text: String) -> Bool {
        let lines = text.prefix(2000).split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        let starts = ["func ", "let ", "var ", "const ", "import ", "def ", "class ", "struct ", "return ",
                      "public ", "private ", "#include", "SELECT ", "<div", "</", "$ ", "git ", "npm "]
        let ends: [Character] = ["{", "}", ";"]
        var score = 0
        for line in lines {
            if starts.contains(where: line.hasPrefix) { score += 1 }
            if let last = line.last, ends.contains(last) { score += 1 }
            if line.contains("=>") || line.contains("();") || line.contains(" == ") { score += 1 }
        }
        return score >= 2
    }
}
