import Foundation
import Observation
import ServiceManagement

enum PanelPosition: String, CaseIterable {
    case caret, center, pointer
}

@MainActor
@Observable
final class Preferences {
    static let visibleRowsRange = 1...15

    /// So viele Einträge zeigt das Panel beim Öffnen; beim Scrollen wächst es weiter.
    var visibleRows: Int {
        didSet { defaults.set(visibleRows, forKey: "visibleRows") }
    }
    var persists: Bool {
        didSet {
            defaults.set(persists, forKey: "persists")
            onPersistsChange?(persists)
        }
    }
    var position: PanelPosition {
        didSet { defaults.set(position.rawValue, forKey: "position") }
    }
    var hotKey: KeyCombo {
        didSet {
            defaults.set(try? JSONEncoder().encode(hotKey), forKey: "hotKey")
            onHotKeyChange?()
        }
    }
    var haptics: Bool {
        didSet { defaults.set(haptics, forKey: "haptics") }
    }
    /// Standard ist reiner Text; ⇧ beim Einfügen kehrt die Wahl jeweils um.
    var pastesPlainText: Bool {
        didSet { defaults.set(pastesPlainText, forKey: "pastesPlainText") }
    }
    /// Neue Bildschirmfotos landen automatisch im Verlauf.
    var importsScreenshots: Bool {
        didSet {
            defaults.set(importsScreenshots, forKey: "importsScreenshots")
            onImportsScreenshotsChange?(importsScreenshots)
        }
    }
    var recognizesText: Bool {
        didSet {
            defaults.set(recognizesText, forKey: "recognizesText")
            onRecognizesTextChange?(recognizesText)
        }
    }
    /// Passwörter aus Passwortmanagern übernehmen (Opt-in). Sie landen im Schlüsselbund und sind gesperrt.
    var capturesPasswords: Bool {
        didSet { defaults.set(capturesPasswords, forKey: "capturesPasswords") }
    }
    /// Einmalcodes nach zwei Minuten löschen.
    var expiresCodes: Bool {
        didSet { defaults.set(expiresCodes, forKey: "expiresCodes") }
    }
    /// Kopieren und Einfügen für den Rückblick zählen.
    var tracksUsage: Bool {
        didSet {
            defaults.set(tracksUsage, forKey: "tracksUsage")
            onTracksUsageChange?(tracksUsage)
        }
    }
    var hotKeyFailed = false
    /// macOS hat das Lesen eines Bildschirmfotos verweigert (geschützter Ordner).
    var screenshotAccessDenied = false
    var loginItemError: String?
    private(set) var launchesAtLogin = SMAppService.mainApp.status == .enabled

    @ObservationIgnored var onPersistsChange: ((Bool) -> Void)?
    @ObservationIgnored var onHotKeyChange: (() -> Void)?
    @ObservationIgnored var onRecognizesTextChange: ((Bool) -> Void)?
    @ObservationIgnored var onImportsScreenshotsChange: ((Bool) -> Void)?
    @ObservationIgnored var onTracksUsageChange: ((Bool) -> Void)?
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [
            "visibleRows": 5, "persists": true, "haptics": true, "recognizesText": true,
            "pastesPlainText": true, "importsScreenshots": true,
            "capturesPasswords": false, "expiresCodes": true, "tracksUsage": true,
            "position": PanelPosition.caret.rawValue,
        ])
        visibleRows = min(max(defaults.integer(forKey: "visibleRows"), Self.visibleRowsRange.lowerBound),
                          Self.visibleRowsRange.upperBound)
        persists = defaults.bool(forKey: "persists")
        position = PanelPosition(rawValue: defaults.string(forKey: "position") ?? "") ?? .caret
        haptics = defaults.bool(forKey: "haptics")
        recognizesText = defaults.bool(forKey: "recognizesText")
        pastesPlainText = defaults.bool(forKey: "pastesPlainText")
        importsScreenshots = defaults.bool(forKey: "importsScreenshots")
        capturesPasswords = defaults.bool(forKey: "capturesPasswords")
        expiresCodes = defaults.bool(forKey: "expiresCodes")
        tracksUsage = defaults.bool(forKey: "tracksUsage")
        hotKey = defaults.data(forKey: "hotKey")
            .flatMap { try? JSONDecoder().decode(KeyCombo.self, from: $0) } ?? .standard
    }

    func setLaunchesAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginItemError = nil
        } catch {
            loginItemError = error.localizedDescription
        }
        launchesAtLogin = SMAppService.mainApp.status == .enabled
    }
}
