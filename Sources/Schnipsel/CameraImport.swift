import AppKit
import PDFKit

/// iPhone als Kamera (Integrationskamera): „Foto aufnehmen“ und „Dokumente scannen“.
/// macOS füllt den Menüpunkt selbst mit den Geräten in der Nähe; die Bilder kommen über `readSelection`.
@MainActor
final class CameraImporter {
    let view = RequestorView()
    /// Liefert die aufgenommenen Seiten als PNG.
    var onImport: (([Data]) -> Void)?
    private(set) var isWaiting = false

    init() {
        view.onRead = { [weak self] pasteboard in
            MainActor.assumeIsolated { self?.read(pasteboard) ?? false }
        }
    }

    func showMenu() {
        guard let window = view.window else { return }
        window.makeKey()
        window.makeFirstResponder(view)
        let menu = NSMenu()
        let item = NSMenuItem(title: "Vom iPhone importieren", action: nil, keyEquivalent: "")
        item.identifier = NSMenuItem.importFromDeviceIdentifier
        menu.addItem(item)
        menu.addItem(.separator())
        let hint = NSMenuItem(title: "iPhone in der Nähe, gleiche Apple-ID, WLAN und Bluetooth an", action: nil, keyEquivalent: "")
        hint.isEnabled = false
        menu.addItem(hint)
        isWaiting = true
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: view.bounds.height), in: view)
        // Wird nichts gewählt, wartet Schnipsel nicht ewig.
        DispatchQueue.main.asyncAfter(deadline: .now() + 180) { [weak self] in
            MainActor.assumeIsolated { self?.isWaiting = false }
        }
    }

    private func read(_ pasteboard: NSPasteboard) -> Bool {
        isWaiting = false
        var pages: [Data] = []
        if let pdf = pasteboard.data(forType: .pdf), let document = PDFDocument(data: pdf) {
            for index in 0..<document.pageCount {
                guard let page = document.page(at: index) else { continue }
                let bounds = page.bounds(for: .mediaBox)
                let image = page.thumbnail(of: NSSize(width: bounds.width * 2, height: bounds.height * 2), for: .mediaBox)
                if let tiff = image.tiffRepresentation, let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
                    pages.append(png)
                }
            }
        } else if let image = NSImage(pasteboard: pasteboard), let tiff = image.tiffRepresentation,
                  let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            pages.append(png)
        }
        guard !pages.isEmpty else { return false }
        onImport?(pages)
        return true
    }
}

final class RequestorView: NSView, NSServicesMenuRequestor {
    var onRead: ((NSPasteboard) -> Bool)?

    override var acceptsFirstResponder: Bool { true }

    override func validRequestor(forSendType sendType: NSPasteboard.PasteboardType?,
                                 returnType: NSPasteboard.PasteboardType?) -> Any? {
        if sendType == nil, let returnType, returnType == .pdf || NSImage.imageTypes.contains(returnType.rawValue) {
            return self
        }
        return super.validRequestor(forSendType: sendType, returnType: returnType)
    }

    func readSelection(from pasteboard: NSPasteboard) -> Bool {
        onRead?(pasteboard) ?? false
    }

    func writeSelection(to pasteboard: NSPasteboard, types: [NSPasteboard.PasteboardType]) -> Bool {
        false
    }
}
