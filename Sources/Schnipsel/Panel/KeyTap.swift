import AppKit
import CoreGraphics

/// Nimmt Tastendrücke entgegen, solange das Panel offen ist, ohne dass es Schlüsselfenster wird.
/// So bleiben schwebende Fenster wie Spotlight offen und bekommen danach das Einfügen.
/// Braucht die Freigabe „Bedienungshilfen“ und läuft nur, solange das Panel sichtbar ist.
final class KeyTap {
    /// Gibt `true` zurück, wenn der Tastendruck verbraucht wurde.
    var handler: ((NSEvent) -> Bool)?

    private var port: CFMachPort?
    private var source: CFRunLoopSource?
    /// Zu verschluckten Tastendrücken gehört auch das Loslassen.
    private var swallowed: Set<Int64> = []

    func start() -> Bool {
        stop()
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue) | CGEventMask(1 << CGEventType.keyUp.rawValue)
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                           eventsOfInterest: mask, callback: keyTapCallback,
                                           userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return false }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        self.port = port
        self.source = source
        return true
    }

    func stop() {
        if let port {
            CGEvent.tapEnable(tap: port, enable: false)
            CFMachPortInvalidate(port)
        }
        if let source {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        port = nil
        source = nil
        swallowed.removeAll()
    }

    fileprivate func process(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let port { CGEvent.tapEnable(tap: port, enable: true) }
        case .keyDown:
            let code = event.getIntegerValueField(.keyboardEventKeycode)
            if let keyEvent = NSEvent(cgEvent: event), handler?(keyEvent) == true {
                swallowed.insert(code)
                return nil
            }
        case .keyUp:
            if swallowed.remove(event.getIntegerValueField(.keyboardEventKeycode)) != nil { return nil }
        default:
            break
        }
        return Unmanaged.passUnretained(event)
    }
}

private func keyTapCallback(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent,
                            userInfo: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    guard let userInfo else { return Unmanaged.passUnretained(event) }
    return Unmanaged<KeyTap>.fromOpaque(userInfo).takeUnretainedValue().process(type, event)
}
