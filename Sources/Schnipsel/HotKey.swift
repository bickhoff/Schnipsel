import AppKit
import Carbon.HIToolbox

struct KeyCombo: Codable, Equatable {
    var keyCode: UInt32
    /// Carbon-Modifier (`cmdKey`, `optionKey`, …).
    var modifiers: UInt32
    var key: String

    static let standard = KeyCombo(keyCode: UInt32(kVK_ANSI_1), modifiers: UInt32(cmdKey), key: "1")

    var display: String {
        var result = ""
        if modifiers & UInt32(controlKey) != 0 { result += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { result += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { result += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { result += "⌘" }
        return result + key
    }

    /// `nil`, wenn kein ⌘, ⌥ oder ⌃ dabei ist – sonst würde normales Tippen abgefangen.
    init?(event: NSEvent) {
        var carbon: UInt32 = 0
        if event.modifierFlags.contains(.command) { carbon |= UInt32(cmdKey) }
        if event.modifierFlags.contains(.option) { carbon |= UInt32(optionKey) }
        if event.modifierFlags.contains(.control) { carbon |= UInt32(controlKey) }
        guard carbon != 0 else { return nil }
        if event.modifierFlags.contains(.shift) { carbon |= UInt32(shiftKey) }

        let named: [Int: String] = [kVK_Space: "Leertaste", kVK_Return: "↩", kVK_Tab: "⇥",
                                    kVK_LeftArrow: "←", kVK_RightArrow: "→",
                                    kVK_UpArrow: "↑", kVK_DownArrow: "↓"]
        let characters = event.characters(byApplyingModifiers: [])?.uppercased() ?? ""
        guard let label = named[Int(event.keyCode)] ?? (characters.isEmpty ? nil : characters) else { return nil }
        self.init(keyCode: UInt32(event.keyCode), modifiers: carbon, key: label)
    }

    init(keyCode: UInt32, modifiers: UInt32, key: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.key = key
    }
}

/// Systemweites Tastenkürzel. Die Carbon-API braucht keine Berechtigung und kostet im Leerlauf nichts.
@MainActor
final class HotKey {
    var onPress: (() -> Void)?

    private var reference: EventHotKeyRef?
    private var handler: EventHandlerRef?

    init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, userData in
            guard let userData else { return noErr }
            let hotKey = Unmanaged<HotKey>.fromOpaque(userData).takeUnretainedValue()
            DispatchQueue.main.async {
                MainActor.assumeIsolated { hotKey.onPress?() }
            }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    @discardableResult
    func register(_ combo: KeyCombo) -> Bool {
        unregister()
        let id = EventHotKeyID(signature: 0x534E5053 /* "SNPS" */, id: 1)
        let status = RegisterEventHotKey(combo.keyCode, combo.modifiers, id,
                                         GetApplicationEventTarget(), 0, &reference)
        return status == noErr
    }

    func unregister() {
        if let reference { UnregisterEventHotKey(reference) }
        reference = nil
    }
}
