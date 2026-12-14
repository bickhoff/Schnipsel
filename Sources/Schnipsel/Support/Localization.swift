import Foundation

/// Herkunftsnamen, die Schnipsel selbst vergibt. Gespeichert werden sie stabil auf Deutsch,
/// angezeigt in der Sprache des Systems – auch für Einträge, die vor einem Sprachwechsel entstanden sind.
enum SourceName {
    static let screenshot = "Bildschirmfoto"
    static let camera = "iPhone-Kamera"
    static let lifted = "Freigestellt"
    static let otherDevice = "Anderes Gerät"

    static func localized(_ name: String) -> String {
        switch name {
        case screenshot: String(localized: "Bildschirmfoto")
        case camera: String(localized: "iPhone-Kamera")
        case lifted: String(localized: "Freigestellt")
        case otherDevice: String(localized: "Anderes Gerät")
        default: name
        }
    }
}

/// Begriffe der Bilderkennung. Sie werden auf Deutsch gespeichert, weil die Einordnung nach Themen
/// mit ihnen arbeitet, und erst beim Anzeigen übersetzt.
enum ImageLabel {
    static func localized(_ label: String) -> String {
        switch label {
        case "Dokument": String(localized: "Dokument")
        case "Text": String(localized: "Text")
        case "Bildschirmfoto": String(localized: "Bildschirmfoto")
        case "Menschen": String(localized: "Menschen")
        case "Person": String(localized: "Person")
        case "Essen": String(localized: "Essen")
        case "Draußen": String(localized: "Draußen")
        case "Drinnen": String(localized: "Drinnen")
        case "Tier": String(localized: "Tier")
        case "Katze": String(localized: "Katze")
        case "Hund": String(localized: "Hund")
        case "Pflanze": String(localized: "Pflanze")
        case "Himmel": String(localized: "Himmel")
        case "Auto": String(localized: "Auto")
        case "Gebäude": String(localized: "Gebäude")
        case "Karte": String(localized: "Karte")
        case "Diagramm": String(localized: "Diagramm")
        case "Beleg": String(localized: "Beleg")
        case "Computer": String(localized: "Computer")
        case "Technik": String(localized: "Technik")
        case "Zeichnung": String(localized: "Zeichnung")
        case "Kunst": String(localized: "Kunst")
        case "Illustration": String(localized: "Illustration")
        case "Grafik": String(localized: "Grafik")
        case "Logo": String(localized: "Logo")
        case "Bildschirm": String(localized: "Bildschirm")
        default: label
        }
    }
}

/// Die Sprache, in der Apple Intelligence Titel vorschlagen soll: die der App-Oberfläche.
enum AppLanguage {
    static var isGerman: Bool { Bundle.main.preferredLocalizations.first?.hasPrefix("de") ?? true }
    static var name: String { isGerman ? "Deutsch" : "English" }
}
