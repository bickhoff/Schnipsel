import CryptoKit
import Foundation

public enum ClipKind: String, Codable, Sendable {
    case text, link, color, code, image, files
}

/// Ein Eintrag im Verlauf. Gespeichert wird ausschließlich reiner Text –
/// Formatierungen (RTF, HTML) werden gar nicht erst übernommen.
public struct ClipItem: Identifiable, Codable, Equatable, Sendable {
    /// Längere Texte liegen vollständig in einer eigenen Datei, damit der Index schlank bleibt.
    public static let inlineTextLimit = 32_000
    /// So viel Text bleibt bei langen Einträgen im Index, für Vorschau und Suche.
    public static let indexTextLength = 8_000

    public var id = UUID()
    public var kind: ClipKind
    /// Reiner Text. Bei Dateien die Pfade (zeilenweise), bei Bildern leer,
    /// bei sehr langen Texten nur der Anfang.
    public var text: String
    /// Einmalig berechnete Vorschau, damit beim Zeichnen nichts gerechnet werden muss.
    public var preview: String
    public var characterCount: Int = 0
    public var filePaths: [String] = []
    /// Bilddaten oder der volle Text langer Einträge im Blob-Ordner.
    public var blobName: String?
    public var pixelWidth: Int = 0
    public var pixelHeight: Int = 0
    public var sourceApp: String?
    public var sourceBundleID: String?
    public var date = Date()
    /// Erkennt identische Inhalte.
    public var fingerprint: String
    /// In Bildern erkannter Text. `nil`: noch nicht untersucht, leer: nichts gefunden.
    public var ocrText: String?
    /// Gesetzt, solange der Eintrag angeheftet ist.
    public var pinnedAt: Date?
    /// Datei mit der ursprünglichen Formatierung (RTF, HTML), falls die Quelle welche hatte.
    public var formattingName: String?
    /// Einmalcode, der eingefügt wird (statt des ganzen Textes); der Eintrag verfällt zu `expiresAt`.
    public var oneTimeCode: String?
    public var expiresAt: Date?
    /// Nur mit Touch ID nutzbar.
    public var locked: Bool?
    /// Passwort: Der Inhalt liegt im Schlüsselbund, nicht im Verlauf.
    public var secret: Bool?
    /// Kam per Handoff von einem anderen Gerät (iPhone, iPad, Mac).
    public var remote: Bool?

    public var isLocked: Bool { locked == true || secret == true }
    public var isSecret: Bool { secret == true }
    public var isRemote: Bool { remote == true }

    /// Ergebnis, falls der Text eine Rechnung ist.
    public var mathResult: Double? {
        kind == .text ? MathExpression.evaluate(text) : nil
    }

    public var isPinned: Bool { pinnedAt != nil }

    /// Erkannter Text, falls es welchen gibt.
    public var recognizedText: String? {
        guard let ocrText, !ocrText.isEmpty else { return nil }
        return ocrText
    }

    public static func text(_ text: String) -> ClipItem {
        let kind = Classifier.classify(text)
        let hash = digest(Data(text.utf8))
        let isLong = text.utf8.count > inlineTextLimit
        return ClipItem(
            kind: kind,
            text: isLong ? String(text.prefix(indexTextLength)) : text,
            preview: makePreview(text, kind: kind),
            characterCount: text.count,
            blobName: isLong ? hash + ".txt" : nil,
            fingerprint: "t:" + hash
        )
    }

    /// Ein Passwort: Im Eintrag steht nur ein Platzhalter, der Inhalt kommt in den Schlüsselbund.
    public static func secret(_ text: String) -> ClipItem {
        ClipItem(kind: .text, text: "", preview: "Passwort", characterCount: text.count,
                 fingerprint: "s:" + digest(Data(text.utf8)), locked: true, secret: true)
    }

    public static func files(_ paths: [String]) -> ClipItem {
        let names = paths.map { ($0 as NSString).lastPathComponent }
        return ClipItem(
            kind: .files,
            text: paths.joined(separator: "\n"),
            preview: names.joined(separator: ", "),
            filePaths: paths,
            fingerprint: "f:" + digest(Data(paths.joined(separator: "\n").utf8))
        )
    }

    public static func image(png: Data, width: Int, height: Int) -> ClipItem {
        let hash = digest(png)
        return ClipItem(
            kind: .image,
            text: "",
            preview: "Bild",
            blobName: hash + ".png",
            pixelWidth: width,
            pixelHeight: height,
            fingerprint: "i:" + hash
        )
    }

    static func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    static func makePreview(_ text: String, kind: ClipKind) -> String {
        let trimmed = text.prefix(4000).trimmingCharacters(in: .whitespacesAndNewlines)
        let head = String(trimmed.prefix(400))
        if kind == .code {
            return head.split(separator: "\n")
                .map { $0.replacingOccurrences(of: "\t", with: "  ") }
                .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
                .prefix(2)
                .joined(separator: "\n")
        }
        return head.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
