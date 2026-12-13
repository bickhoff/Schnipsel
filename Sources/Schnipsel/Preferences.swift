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
    var recognizesText: Bool {
        didSet {
            defaults.set(recognizesText, forKey: "recognizesText")
            onRecognizesTextChange?(recognizesText)
        }
    }
    var hotKeyFailed = false
    var loginItemError: String?
    private(set) var launchesAtLogin = SMAppService.mainApp.status == .enabled

    @ObservationIgnored var onPersistsChange: ((Bool) -> Void)?
    @ObservationIgnored var onHotKeyChange: (() -> Void)?
    @ObservationIgnored var onRecognizesTextChange: ((Bool) -> Void)?
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [
            "visibleRows": 5, "persists": true, "haptics": true, "recognizesText": true,
            "position": PanelPosition.caret.rawValue,
        ])
        visibleRows = min(max(defaults.integer(forKey: "visibleRows"), Self.visibleRowsRange.lowerBound),
                          Self.visibleRowsRange.upperBound)
        persists = defaults.bool(forKey: "persists")
        position = PanelPosition(rawValue: defaults.string(forKey: "position") ?? "") ?? .caret
        haptics = defaults.bool(forKey: "haptics")
        recognizesText = defaults.bool(forKey: "recognizesText")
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
