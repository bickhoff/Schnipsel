import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Textaufgaben für Apples Sprachmodell. Läuft vollständig auf dem Mac (ab macOS 26, mit Apple Intelligence).
enum IntelligenceTask: String, CaseIterable, Identifiable {
    case fix, summarize, friendly, formal, bullets, english, german

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fix: String(localized: "Rechtschreibung korrigieren")
        case .summarize: String(localized: "Zusammenfassen")
        case .friendly: String(localized: "Freundlicher formulieren")
        case .formal: String(localized: "Professioneller formulieren")
        case .bullets: String(localized: "Als Stichpunkte")
        case .english: String(localized: "Auf Englisch übersetzen")
        case .german: String(localized: "Auf Deutsch übersetzen")
        }
    }

    var symbol: String {
        switch self {
        case .fix: "checkmark.seal"
        case .summarize: "text.append"
        case .friendly: "face.smiling"
        case .formal: "briefcase"
        case .bullets: "list.bullet"
        case .english, .german: "globe"
        }
    }

    var instruction: String {
        switch self {
        case .fix: "Korrigiere Rechtschreibung, Grammatik und Zeichensetzung. Ändere sonst nichts und behalte die Sprache bei."
        case .summarize: "Fasse den Text in ein bis drei Sätzen zusammen, in der Sprache des Textes."
        case .friendly: "Formuliere den Text freundlicher und wärmer. Bedeutung und Sprache bleiben gleich."
        case .formal: "Formuliere den Text höflich und professionell. Bedeutung und Sprache bleiben gleich."
        case .bullets: "Fasse den Text als kurze Stichpunkte zusammen, jede Zeile beginnt mit „• “."
        case .english: "Übersetze den Text ins Englische."
        case .german: "Übersetze den Text ins Deutsche."
        }
    }
}

enum Intelligence {
    enum Failure: LocalizedError {
        case unavailable
        var errorDescription: String? { String(localized: "Apple Intelligence ist auf diesem Mac nicht verfügbar oder nicht eingeschaltet.") }
    }

    static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *), case .available = SystemLanguageModel.default.availability { return true }
        #endif
        return false
    }

    /// Freie Frage an das Modell, etwa zum Einordnen von Bildschirmfotos.
    static func ask(_ prompt: String) async throws -> String {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            let session = LanguageModelSession(instructions: "Du antwortest knapp und genau im verlangten Format.")
            return try await session.respond(to: prompt).content
        }
        #endif
        throw Failure.unavailable
    }

    static func run(_ task: IntelligenceTask, on text: String) async throws -> String {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            let session = LanguageModelSession(instructions: """
                Du bist ein Schreibassistent. Antworte ausschließlich mit dem Ergebnis – ohne Einleitung, \
                ohne Anführungszeichen, ohne Erklärung.
                """)
            let response = try await session.respond(to: "\(task.instruction)\n\nText:\n\(text.prefix(6000))")
            return response.content.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        #endif
        throw Failure.unavailable
    }
}
