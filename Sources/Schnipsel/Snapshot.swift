import AppKit
import SchnipselCore
import SwiftUI

/// Rendert Zustände des Panels als PNG (`--snapshot <Ordner>`), um das Layout ohne
/// Bildschirmaufnahme zu prüfen. Liquid Glass erscheint dabei nur angenähert.
@MainActor
enum Snapshot {
    static func render(store: HistoryStore, to folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let items = store.items
        func id(_ kind: ClipKind) -> ClipItem.ID? { items.first { $0.kind == kind }?.id }

        let variants: [(String, ColorScheme, (PanelModel) -> Void)] = [
            ("01-hell", .light, { $0.selection = 2 }),
            ("02-dunkel", .dark, { $0.selection = 2 }),
            ("03-hover", .light, { $0.selection = 3; $0.hovered = 3; $0.pointerX = 380 }),
            ("04-einfuegen", .dark, { $0.selection = 1; $0.pastingID = items[1].id }),
            ("05-suche", .light, { model in
                model.query = "rech"
                model.displayed = store.filtered(SearchQuery("rech"))
            }),
            ("06-gescrollt", .dark, { model in
                model.listHeight = model.maxListHeight
                model.scrollOffset = Metrics.rowStep * 1.5
                model.selection = 4
                model.isScrolling = true
            }),
            ("07-vorschau-bild", .dark, { preview($0, id(.image), store) }),
            ("08-vorschau-farbe", .light, { preview($0, id(.color), store) }),
            ("09-vorschau-code", .dark, { preview($0, id(.code), store) }),
            ("10-keine-treffer", .light, { model in
                model.query = "xyz"
                model.displayed = []
            }),
            ("11-freigabe", .light, { $0.canPaste = false }),
            ("12-wird-erkannt", .dark, { _ in
                if let image = items.first(where: { $0.kind == .image }) { store.setRecognizing(image.fingerprint, true) }
            }),
        ]
        renderDashboard(to: folder.appendingPathComponent("13-rueckblick.png"))
        for (name, scheme, configure) in variants {
            let model = PanelModel()
            model.isShown = true
            model.displayed = items
            model.totalCount = items.count
            model.baseListHeight = Metrics.listHeight(rows: 6)
            model.listHeight = model.baseListHeight
            model.maxListHeight = Metrics.listHeight(rows: 9)
            model.previewHeight = 340
            configure(model)
            write(HistoryView(store: store, model: model, actions: PanelActions()), model: model, scheme: scheme,
                  to: folder.appendingPathComponent(name + ".png"))
        }
    }

    private static func preview(_ model: PanelModel, _ id: ClipItem.ID?, _ store: HistoryStore) {
        guard let id, let index = model.displayed.firstIndex(where: { $0.id == id }) else { return }
        model.selection = index
        let content = store.previewContent(for: model.displayed[index])
        model.previewText = content.text
        model.previewImage = content.image
        if let url = store.blobURL(for: model.displayed[index]), model.displayed[index].kind == .image {
            model.previewLines = TextRecognizer.recognizeLines(imageAt: url)
        }
        model.previewID = id
    }

    private static func write(_ view: HistoryView, model: PanelModel, scheme: ColorScheme, to url: URL) {
        let height = Metrics.chromeHeight(banner: !model.canPaste) + model.visibleListHeight
        let size = CGSize(width: Metrics.width + 2 * Metrics.margin, height: height + 2 * Metrics.margin)
        let content = ZStack(alignment: .top) {
            Backdrop(dark: scheme == .dark)
            view
        }
        .frame(width: size.width, height: size.height)
        .environment(\.colorScheme, scheme)
        .environment(\.isSnapshot, true)

        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        guard let image = renderer.cgImage,
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { return }
        try? png.write(to: url)
    }

    /// Rückblick mit erfundenen, gleichmäßig verteilten Beispieldaten.
    private static func renderDashboard(to url: URL) {
        let usage = UsageStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("schnipsel-usage-demo"), seed: [])
        let apps: [(String, String)] = [("Safari", "com.apple.Safari"), ("Mail", "com.apple.mail"), ("Notizen", "com.apple.Notes"),
                                        ("Terminal", "com.apple.Terminal"), ("Nachrichten", "com.apple.MobileSMS")]
        let kinds: [ClipKind] = [.text, .text, .link, .code, .image, .text, .color]
        var events: [UsageEvent] = []
        for index in 0..<260 {
            let date = Date().addingTimeInterval(-Double(index * 2341 % (7 * 86_400)))
            let app = apps[index * 7 % apps.count]
            events.append(UsageEvent(action: index % 3 == 0 ? .paste : .copy, date: date, kind: kinds[index % kinds.count],
                                     app: app.0, bundleID: app.1, characters: 120 + index % 300,
                                     fingerprint: index % 5 == 0 ? "fav" : "x\(index)", preview: "Musterstraße 12, 10115 Berlin"))
        }
        usage.replace(with: events.sorted { $0.date < $1.date })
        let content = DashboardView(usage: usage, showsFinalState: true)
            .frame(width: 860, height: 900)
            .environment(\.colorScheme, .light)
            .environment(\.isSnapshot, true)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 1.5
        guard let image = renderer.cgImage,
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { return }
        try? png.write(to: url)
    }

    /// Ein Kassenbon als Beispielbild, damit Vorschau und Texterkennung etwas zu zeigen haben.
    static func receiptImage() -> Data {
        let size = NSSize(width: 900, height: 360)
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
                                      bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                      colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSGradient(starting: NSColor(calibratedRed: 0.98, green: 0.97, blue: 0.94, alpha: 1),
                   ending: NSColor(calibratedRed: 0.93, green: 0.92, blue: 0.88, alpha: 1))!
            .draw(in: NSRect(origin: .zero, size: size), angle: -90)
        let ink = NSColor(white: 0.12, alpha: 1)
        let lines: [(String, CGFloat, NSFont.Weight, CGFloat)] = [
            ("Rechnung Nr. 4711", 54, .bold, 250),
            ("Studio Nord · Gestaltung", 30, .regular, 190),
            ("Betrag: 1.240,00 € · fällig am 20.12.", 30, .medium, 120),
        ]
        for (text, size, weight, y) in lines {
            NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight),
                                                          .foregroundColor: ink])
                .draw(at: NSPoint(x: 56, y: y))
        }
        NSGraphicsContext.restoreGraphicsState()
        return bitmap.representation(using: .png, properties: [:])!
    }
}

/// Ein unruhiger Hintergrund, damit Glas und Schatten beurteilbar sind.
private struct Backdrop: View {
    let dark: Bool

    var body: some View {
        ZStack {
            LinearGradient(colors: dark
                           ? [Color(red: 0.07, green: 0.09, blue: 0.14), Color(red: 0.16, green: 0.12, blue: 0.13)]
                           : [Color(red: 0.84, green: 0.89, blue: 0.96), Color(red: 0.97, green: 0.91, blue: 0.86)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(Color.orange.opacity(0.45)).frame(width: 320).blur(radius: 70).offset(x: -220, y: 60)
            Circle().fill(Color.teal.opacity(0.4)).frame(width: 340).blur(radius: 80).offset(x: 240, y: 260)
        }
    }
}
