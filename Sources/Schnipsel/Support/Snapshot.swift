import AppKit
import SchnipselCore
import SwiftUI

/// Rendert Zustände des Panels als PNG (`--snapshot <Ordner>`), um das Layout ohne
/// Bildschirmaufnahme zu prüfen. Liquid Glass erscheint dabei nur angenähert.
@MainActor
enum Snapshot {
    private static var de: Bool { AppLanguage.isGerman }
    static var demoAddress: String { de ? "Musterstraße 12, 10115 Berlin" : "1 Infinite Loop, Cupertino, CA 95014" }
    private static var demoQuery: String { de ? "rech" : "inv" }

    /// Ein kleines Angebot als PDF, damit die Dateivorschau etwas zu zeigen hat.
    static func demoPDF() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(de ? "Angebot Studio Nord.pdf" : "Proposal Studio North.pdf")
        var box = CGRect(x: 0, y: 0, width: 595, height: 842)
        guard let context = CGContext(url as CFURL, mediaBox: &box, nil) else { return url }
        context.beginPDFPage(nil)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        NSColor(calibratedRed: 0.0, green: 0.48, blue: 1.0, alpha: 1).setFill()
        NSRect(x: 0, y: 782, width: 595, height: 60).fill()
        let lines: [(String, CGFloat, NSFont.Weight, CGFloat)] = [
            ("Studio Nord", 18, .bold, 800),
            (de ? "Angebot Nr. 2026-118" : "Proposal No. 2026-118", 30, .bold, 700),
            (de ? "Gestaltung einer Mac-App" : "Design of a Mac app", 16, .regular, 664),
            (de ? "Konzept und Entwürfe" : "Concept and drafts", 13, .regular, 600),
            (de ? "Umsetzung in SwiftUI" : "Implementation in SwiftUI", 13, .regular, 576),
            (de ? "Gesamt: 4.800,00 €" : "Total: $4,800.00", 16, .semibold, 520),
        ]
        for (text, size, weight, y) in lines {
            NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight),
                                                          .foregroundColor: y == 800 ? NSColor.white : NSColor(white: 0.12, alpha: 1)])
                .draw(at: NSPoint(x: 56, y: y))
        }
        NSColor(white: 0.85, alpha: 1).setFill()
        for row in 0..<8 { NSRect(x: 56, y: 460 - CGFloat(row) * 22, width: row % 3 == 2 ? 300 : 483, height: 8).fill() }
        NSGraphicsContext.restoreGraphicsState()
        context.endPDFPage()
        context.closePDF()
        return url
    }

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
                model.query = demoQuery
                model.displayed = store.filtered(SearchQuery(demoQuery))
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
            ("16-vorschau-datei", .light, { preview($0, id(.files), store) }),
            ("12-wird-erkannt", .dark, { _ in
                if let image = items.first(where: { $0.kind == .image }) { store.setRecognizing(image.fingerprint, true) }
            }),
        ]
        renderDashboard(to: folder.appendingPathComponent("13-rueckblick.png"))
        renderLibrary(to: folder.appendingPathComponent("14-bildschirmfotos.png"), scheme: .light)
        renderLibrary(to: folder.appendingPathComponent("15-bildschirmfotos-dunkel.png"), scheme: .dark)
        // Einzelbilder ohne Hintergrund für das Demo-GIF der README (Tools/make_demo_gif.swift).
        let query = de ? "dank" : "than"
        var demo: [(String, ColorScheme, (PanelModel) -> Void)] = [("demo-liste", .light, { $0.selection = 0 })]
        for length in 1...query.count {
            let typed = String(query.prefix(length))
            demo.append(("demo-suche-\(length)", .light, { model in
                model.query = typed
                model.displayed = store.filtered(SearchQuery(typed))
            }))
        }
        for (name, scheme, configure) in demo {
            let model = panelModel(items)
            configure(model)
            write(HistoryView(store: store, model: model, actions: PanelActions()), model: model, scheme: scheme,
                  backdrop: false, to: folder.appendingPathComponent(name + ".png"))
        }
        for (name, scheme, configure) in variants {
            let model = panelModel(items)
            configure(model)
            write(HistoryView(store: store, model: model, actions: PanelActions()), model: model, scheme: scheme,
                  to: folder.appendingPathComponent(name + ".png"))
        }
    }

    private static func panelModel(_ items: [ClipItem]) -> PanelModel {
        let model = PanelModel()
        model.isShown = true
        model.displayed = items
        model.totalCount = items.count
        model.baseListHeight = Metrics.listHeight(rows: 6)
        model.listHeight = model.baseListHeight
        model.maxListHeight = Metrics.listHeight(rows: 9)
        model.previewHeight = 340
        return model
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

    private static func write(_ view: HistoryView, model: PanelModel, scheme: ColorScheme, backdrop: Bool = true, to url: URL) {
        let height = Metrics.chromeHeight(banner: !model.canPaste) + model.visibleListHeight
        let size = CGSize(width: Metrics.width + 2 * Metrics.margin, height: height + 2 * Metrics.margin)
        let content = ZStack(alignment: .top) {
            if backdrop { Backdrop(dark: scheme == .dark) }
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
        let apps: [(String, String)] = [("Safari", "com.apple.Safari"), ("Mail", "com.apple.mail"), (de ? "Notizen" : "Notes", "com.apple.Notes"),
                                        ("Terminal", "com.apple.Terminal"), (de ? "Nachrichten" : "Messages", "com.apple.MobileSMS")]
        let kinds: [ClipKind] = [.text, .text, .link, .code, .image, .text, .color]
        var events: [UsageEvent] = []
        for index in 0..<420 {
            let date = Date().addingTimeInterval(-Double(index * 2341 % (14 * 86_400)))
            let app = apps[index * 7 % apps.count]
            events.append(UsageEvent(action: index % 3 == 0 ? .paste : .copy, date: date, kind: kinds[index % kinds.count],
                                     app: app.0, bundleID: app.1, characters: 120 + index % 300,
                                     fingerprint: index % 5 == 0 ? "fav" : "x\(index)", preview: demoAddress))
        }
        usage.replace(with: events.sorted { $0.date < $1.date })
        let content = DashboardView(usage: usage, showsFinalState: true)
            .frame(width: 860, height: 1010)
            .environment(\.colorScheme, .light)
            .environment(\.isSnapshot, true)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 1.5
        guard let image = renderer.cgImage,
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { return }
        try? png.write(to: url)
    }

    /// Bildschirmfoto-Manager mit erfundenen Beispielbildern.
    private static func renderLibrary(to url: URL, scheme: ColorScheme) {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("schnipsel-library-demo")
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let samples: [(ScreenshotCategory, String, NSColor, [String], Double)] = de ? [
            (.receipt, "Rechnung Studio Nord", .white, ["Rechnung Nr. 4711", "Betrag: 1.240,00 €"], 0.2),
            (.code, "Swift-Fehler im Build", NSColor(white: 0.12, alpha: 1), ["func greet() -> String {", "  return \"Hallo\"", "}"], 0.4),
            (.chat, "Treffen am Donnerstag", NSColor(calibratedRed: 0.93, green: 0.96, blue: 0.93, alpha: 1), ["Passt dir Donnerstag?", "Ja, 14 Uhr!"], 1.3),
            (.web, "Apple Design Richtlinien", NSColor(calibratedRed: 0.96, green: 0.97, blue: 1, alpha: 1), ["Human Interface Guidelines", "Designing for macOS"], 1.6),
            (.error, "Verbindung fehlgeschlagen", NSColor(calibratedRed: 1, green: 0.97, blue: 0.9, alpha: 1), ["Fehler 503", "Server nicht erreichbar"], 2.4),
            (.mail, "Angebot für Projekt", .white, ["Von: Anna", "Betreff: Angebot"], 3.1),
            (.design, "Farbpalette Entwurf", NSColor(calibratedRed: 0.98, green: 0.92, blue: 0.95, alpha: 1), ["Primär", "Sekundär"], 26),
            (.receipt, "Kassenbon Bäckerei", .white, ["Bäckerei Krume", "Summe 7,40 €"], 30),
        ] : [
            (.receipt, "Invoice Studio North", .white, ["Invoice No. 4711", "Amount: $1,240.00"], 0.2),
            (.code, "Swift build error", NSColor(white: 0.12, alpha: 1), ["func greet() -> String {", "  return \"Hello\"", "}"], 0.4),
            (.chat, "Meeting on Thursday", NSColor(calibratedRed: 0.93, green: 0.96, blue: 0.93, alpha: 1), ["Does Thursday work?", "Yes, 2 pm!"], 1.3),
            (.web, "Apple Design Guidelines", NSColor(calibratedRed: 0.96, green: 0.97, blue: 1, alpha: 1), ["Human Interface Guidelines", "Designing for macOS"], 1.6),
            (.error, "Connection failed", NSColor(calibratedRed: 1, green: 0.97, blue: 0.9, alpha: 1), ["Error 503", "Server unreachable"], 2.4),
            (.mail, "Project proposal", .white, ["From: Anna", "Subject: Proposal"], 3.1),
            (.design, "Color palette draft", NSColor(calibratedRed: 0.98, green: 0.92, blue: 0.95, alpha: 1), ["Primary", "Secondary"], 26),
            (.receipt, "Bakery receipt", .white, ["Crumb Bakery", "Total $7.40"], 30),
        ]
        var records: [ScreenshotRecord] = []
        for (index, sample) in samples.enumerated() {
            let file = directory.appendingPathComponent("demo-\(index).png")
            try? mockScreen(background: sample.2, lines: sample.3).write(to: file)
            var record = ScreenshotRecord(path: file.path, date: Date().addingTimeInterval(-sample.4 * 86_400), modified: Date(),
                                          width: 1600, height: 1000)
            record.category = sample.0
            record.title = sample.1
            record.text = sample.3.joined(separator: "\n")
            record.labels = ["Dokument", "Text", "Bildschirmfoto"]
            record.usedIntelligence = true
            records.append(record)
        }
        let library = ScreenshotLibrary(directory: directory)
        let view = LibraryContent(library: library, records: records, filter: .constant(.all), query: "", selection: .constant(records[1].path))
            .frame(width: 900, height: 1080)
            .environment(\.colorScheme, scheme)
            .environment(\.isSnapshot, true)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1.5
        guard let image = renderer.cgImage,
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { return }
        try? png.write(to: url)
    }

    /// Ein schlichtes „Bildschirmfoto“ mit Hintergrund und ein paar Zeilen Text.
    private static func mockScreen(background: NSColor, lines: [String]) -> Data {
        let size = NSSize(width: 1600, height: 1000)
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1600, pixelsHigh: 1000, bitsPerSample: 8,
                                      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                      bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        background.setFill()
        NSRect(origin: .zero, size: size).fill()
        let dark = background.brightnessComponentSafe < 0.5
        NSColor(white: dark ? 0.2 : 0.9, alpha: 1).setFill()
        NSRect(x: 0, y: 920, width: 1600, height: 80).fill()
        for (index, line) in lines.enumerated() {
            NSAttributedString(string: line, attributes: [
                .font: NSFont.systemFont(ofSize: index == 0 ? 84 : 56, weight: index == 0 ? .bold : .regular),
                .foregroundColor: dark ? NSColor(white: 0.92, alpha: 1) : NSColor(white: 0.12, alpha: 1),
            ]).draw(at: NSPoint(x: 90, y: 720 - CGFloat(index) * 130))
        }
        NSGraphicsContext.restoreGraphicsState()
        return bitmap.representation(using: .png, properties: [:])!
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
            (de ? "Rechnung Nr. 4711" : "Invoice No. 4711", 54, .bold, 250),
            (de ? "Studio Nord · Gestaltung" : "Studio North · Design", 30, .regular, 190),
            (de ? "Betrag: 1.240,00 € · fällig am 20.12." : "Amount: $1,240.00 · due Dec 20", 30, .medium, 120),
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

private extension NSColor {
    var brightnessComponentSafe: CGFloat {
        (usingColorSpace(.deviceRGB) ?? self).brightnessComponent
    }
}
