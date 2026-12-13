import AppKit
import ApplicationServices
import Carbon.HIToolbox

/// Sendet ⌘V an die App, in der man gerade arbeitet. Dafür verlangt macOS „Bedienungshilfen“.
enum Paster {
    static var isAllowed: Bool { AXIsProcessTrusted() }

    /// macOS merkt sich die Freigabe für genau eine Signatur. Ohne Apple-Zertifikat hat jeder
    /// Build eine neue: Der alte Eintrag steht dann auf „an“, gilt aber nicht mehr.
    /// Deshalb wird Schnipsels eigener Eintrag zuerst entfernt, dann trägt der Systemdialog
    /// genau diese Version neu ein und man muss nur noch einschalten.
    static func requestPermission() {
        guard let bundleID = Bundle.main.bundleIdentifier else {
            prompt()
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let reset = Process()
            reset.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
            reset.arguments = ["reset", "Accessibility", bundleID]
            reset.standardOutput = FileHandle.nullDevice
            reset.standardError = FileHandle.nullDevice
            do {
                try reset.run()
                reset.waitUntilExit()
            } catch {
                NSLog("Schnipsel: tccutil fehlgeschlagen: %@", error.localizedDescription)
            }
            DispatchQueue.main.async { prompt() }
        }
    }

    private static func prompt() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    /// Kennzeichnet Schnipsels eigene Tastendrücke, damit der Einfüge-Stapel sie nicht mitzählt.
    static let marker: Int64 = 0x5C4E_1A7E

    static func sendPasteKeystroke() {
        let source = CGEventSource(stateID: .combinedSessionState)
        let key = CGKeyCode(kVK_ANSI_V)
        let down = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: false)
        down?.flags = .maskCommand
        up?.flags = .maskCommand
        down?.setIntegerValueField(.eventSourceUserData, value: marker)
        up?.setIntegerValueField(.eventSourceUserData, value: marker)
        down?.post(tap: .cgSessionEventTap)
        up?.post(tap: .cgSessionEventTap)
    }
}
