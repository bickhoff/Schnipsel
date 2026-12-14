import AppKit
import ApplicationServices

/// Wo wird gerade getippt? Ermittelt über die Bedienungshilfen.
struct FocusInfo {
    /// Rechteck der Einfügemarke in AppKit-Koordinaten.
    var caret: NSRect?
    /// Der Fokus liegt in einem schwebenden Fenster, etwa Spotlight. Würde Schnipsel dort
    /// zum Schlüsselfenster, schlösse es sich und das Einfügen ginge ins Leere.
    var isInFloatingPanel = false
}

enum FocusProbe {
    static func current() -> FocusInfo {
        guard AXIsProcessTrusted() else { return FocusInfo() }
        let systemWide = AXUIElementCreateSystemWide()
        // Hängt eine App, wartet Schnipsel höchstens kurz.
        AXUIElementSetMessagingTimeout(systemWide, 0.15)
        guard let raw = attribute(systemWide, kAXFocusedUIElementAttribute),
              CFGetTypeID(raw) == AXUIElementGetTypeID() else { return FocusInfo() }
        let element = raw as! AXUIElement
        AXUIElementSetMessagingTimeout(element, 0.15)

        var info = FocusInfo()
        var pid: pid_t = 0
        if AXUIElementGetPid(element, &pid) == .success, pid != ProcessInfo.processInfo.processIdentifier {
            let owner = NSRunningApplication(processIdentifier: pid)
            let frontmost = NSWorkspace.shared.frontmostApplication?.processIdentifier
            // Spotlight, Alfred, Raycast & Co. sind Hintergrund-Apps mit schwebenden Fenstern.
            info.isInFloatingPanel = pid != frontmost || owner?.activationPolicy != .regular
        }
        info.caret = caretRect(in: element)
        return info
    }

    private static func caretRect(in element: AXUIElement) -> NSRect? {
        if let raw = attribute(element, kAXSelectedTextRangeAttribute), CFGetTypeID(raw) == AXValueGetTypeID() {
            var range = CFRange()
            if AXValueGetValue(raw as! AXValue, .cfRange, &range) {
                if let rect = bounds(of: range, in: element), rect.height > 0 {
                    return cocoa(rect)
                }
                // Manche Apps liefern für eine leere Auswahl nichts: dann das Zeichen davor nehmen.
                if range.location > 0,
                   let rect = bounds(of: CFRange(location: range.location - 1, length: 1), in: element), rect.height > 0 {
                    return cocoa(CGRect(x: rect.maxX, y: rect.minY, width: 1, height: rect.height))
                }
            }
        }
        // Einzeilige Felder ohne Textposition: unter dem Feld öffnen.
        if let frame = frame(of: element), frame.height > 0, frame.height < 80 {
            return cocoa(frame)
        }
        return nil
    }

    private static func bounds(of range: CFRange, in element: AXUIElement) -> CGRect? {
        var range = range
        guard let value = AXValueCreate(.cfRange, &range) else { return nil }
        var result: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(element, kAXBoundsForRangeParameterizedAttribute as CFString,
                                                         value, &result) == .success,
              let result, CFGetTypeID(result) == AXValueGetTypeID() else { return nil }
        var rect = CGRect.zero
        return AXValueGetValue(result as! AXValue, .cgRect, &rect) ? rect : nil
    }

    private static func frame(of element: AXUIElement) -> CGRect? {
        guard let position = attribute(element, kAXPositionAttribute), CFGetTypeID(position) == AXValueGetTypeID(),
              let size = attribute(element, kAXSizeAttribute), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        var origin = CGPoint.zero
        var extent = CGSize.zero
        guard AXValueGetValue(position as! AXValue, .cgPoint, &origin),
              AXValueGetValue(size as! AXValue, .cgSize, &extent) else { return nil }
        return CGRect(origin: origin, size: extent)
    }

    private static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }

    /// Bedienungshilfen zählen von oben links des Hauptbildschirms, AppKit von unten links.
    private static func cocoa(_ rect: CGRect) -> NSRect? {
        guard let primary = NSScreen.screens.first else { return nil }
        let converted = NSRect(x: rect.minX, y: primary.frame.maxY - rect.maxY, width: rect.width, height: rect.height)
        guard rect.origin != .zero,
              NSScreen.screens.contains(where: { $0.frame.intersects(converted.insetBy(dx: -2, dy: -2)) }) else { return nil }
        return converted
    }
}
