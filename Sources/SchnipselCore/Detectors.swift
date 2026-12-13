import Foundation

/// Erkennt Einmalcodes (2FA, TAN, Bestätigungscodes).
public enum OneTimeCode {
    static let keywords = [
        "code", "bestätigung", "verifizierung", "sicherheits", "verification", "otp", "pin", "tan",
        "einmalpasswort", "passcode", "anmelde", "login", "2fa", "authentifizierung",
    ]

    /// Der Code selbst, wenn der Text wie ein Einmalcode aussieht.
    public static func detect(in text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Nur der Code, etwa aus einer SMS kopiert.
        if trimmed.range(of: #"^\d{3}[ -]?\d{3}$|^\d{4,8}$"#, options: .regularExpression) != nil {
            return trimmed.filter(\.isNumber)
        }
        // Ein kurzer Text mit Schlüsselwort und Ziffernfolge.
        guard trimmed.count <= 300 else { return nil }
        let lower = trimmed.lowercased()
        guard keywords.contains(where: lower.contains),
              let range = trimmed.range(of: #"(?<!\d)(?<!\d[.,])(?:\d{3}[ -]?\d{3}|\d{4,8})(?!\d)(?![.,]\d)"#,
                                        options: .regularExpression) else { return nil }
        return trimmed[range].filter(\.isNumber)
    }
}

/// Rechnet einfache Ausdrücke wie `12 × 7,5 + 3` aus.
/// Bewusst ein eigener kleiner Parser – fremder Text wird nie als Code ausgeführt.
public enum MathExpression {
    public static func evaluate(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (3...200).contains(trimmed.count),
              trimmed.allSatisfy({ "0123456789.,+-*/×÷:()%^ ".contains($0) }),
              trimmed.contains(where: { "+-*/×÷:^%".contains($0) }),
              trimmed.filter(\.isNumber).count >= 2 else { return nil }
        var parser = Parser(normalize(trimmed))
        guard let value = parser.parseExpression(), parser.isAtEnd, value.isFinite else { return nil }
        // Eine bloße Zahl wie „-5“ ist keine Rechnung.
        if Double(trimmed.replacingOccurrences(of: ",", with: ".")) != nil { return nil }
        return value
    }

    /// Ergebnis im Zahlenformat des Systems, ohne Tausenderpunkte.
    public static func format(_ value: Double, locale: Locale = .current) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.maximumFractionDigits = 10
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }

    /// Deutsche Schreibweise: Komma als Dezimalzeichen, Punkt als Tausender.
    static func normalize(_ text: String) -> String {
        var result = text.replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/")
            .replacingOccurrences(of: ":", with: "/")
        if result.contains(",") {
            result = result.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
        }
        return result
    }

    private struct Parser {
        let characters: [Character]
        var index = 0

        init(_ text: String) { characters = Array(text) }

        var isAtEnd: Bool { index >= characters.count }

        mutating func peek() -> Character? { isAtEnd ? nil : characters[index] }

        mutating func parseExpression() -> Double? {
            guard var value = parseTerm() else { return nil }
            while let op = peek(), op == "+" || op == "-" {
                index += 1
                guard let right = parseTerm() else { return nil }
                value = op == "+" ? value + right : value - right
            }
            return value
        }

        mutating func parseTerm() -> Double? {
            guard var value = parseFactor() else { return nil }
            while let op = peek(), op == "*" || op == "/" {
                index += 1
                guard let right = parseFactor() else { return nil }
                if op == "/" && right == 0 { return nil }
                value = op == "*" ? value * right : value / right
            }
            return value
        }

        mutating func parseFactor() -> Double? {
            guard let base = parseUnary() else { return nil }
            if peek() == "^" {
                index += 1
                guard let exponent = parseFactor() else { return nil }
                return pow(base, exponent)
            }
            return base
        }

        mutating func parseUnary() -> Double? {
            if peek() == "-" {
                index += 1
                return parseUnary().map { -$0 }
            }
            guard var value = parsePrimary() else { return nil }
            if peek() == "%" {
                index += 1
                value /= 100
            }
            return value
        }

        mutating func parsePrimary() -> Double? {
            if peek() == "(" {
                index += 1
                guard let value = parseExpression(), peek() == ")" else { return nil }
                index += 1
                return value
            }
            let start = index
            while let character = peek(), character.isNumber || character == "." { index += 1 }
            guard index > start else { return nil }
            return Double(String(characters[start..<index]))
        }
    }
}

/// Termine, Adressen, Telefonnummern und Links in einem Text.
public struct DetectedData: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case date(Date, duration: TimeInterval)
        case address(String)
        case phone(String)
        case link(URL)
    }

    public let kind: Kind
    public let text: String

    public static func detect(in text: String) -> [DetectedData] {
        guard text.count <= 4000,
              let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue
                  | NSTextCheckingResult.CheckingType.address.rawValue
                  | NSTextCheckingResult.CheckingType.phoneNumber.rawValue
                  | NSTextCheckingResult.CheckingType.link.rawValue) else { return [] }
        let source = text as NSString
        var found: [DetectedData] = []
        for match in detector.matches(in: text, range: NSRange(location: 0, length: source.length)) {
            let snippet = source.substring(with: match.range)
            switch match.resultType {
            case .date:
                if let date = match.date { found.append(.init(kind: .date(date, duration: match.duration), text: snippet)) }
            case .address:
                found.append(.init(kind: .address(snippet), text: snippet))
            case .phoneNumber:
                found.append(.init(kind: .phone(match.phoneNumber ?? snippet), text: snippet))
            case .link:
                if let url = match.url, url.scheme != "mailto" || true { found.append(.init(kind: .link(url), text: snippet)) }
            default:
                break
            }
        }
        // Höchstens sechs, ohne Wiederholungen.
        var seen = Set<String>()
        return found.filter { seen.insert($0.text).inserted }.prefix(6).map { $0 }
    }
}
