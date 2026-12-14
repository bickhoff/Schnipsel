import AppKit

// Zeichnet die Anleitung, die im DMG liegt: je Sprache Einrichtung, Funktionen und Werkzeuge,
// erst auf Englisch, dann auf Deutsch.
// Aufruf: swift make_guide.swift <ziel.pdf> <AppIcon.icns> <version>
let arguments = CommandLine.arguments
let output = URL(fileURLWithPath: arguments[1])
let icon = NSImage(contentsOf: URL(fileURLWithPath: arguments[2]))
let version = arguments[3]

let page = CGRect(x: 0, y: 0, width: 595, height: 842) // A4
let margin: CGFloat = 56
let accent = NSColor(calibratedRed: 0.0, green: 0.48, blue: 1.0, alpha: 1)
let ink = NSColor(white: 0.11, alpha: 1)
let muted = NSColor(white: 0.42, alpha: 1)
let tile = NSColor(white: 0.955, alpha: 1)

struct Step {
    let title: String
    let body: String
    var note: String?
}

/// Alle Texte einer Sprache. Die Anleitung enthält erst die englische, dann die deutsche Fassung.
struct Texts {
    let steps: [Step]
    let features: [(String, String, String)]
    let tools: [(String, String, String)]
    let shortcuts: [(String, String)]
    let setupTitle, setupSubtitle, featuresTitle, featuresSubtitle, shortcutsTitle, toolsTitle, toolsSubtitle, footer: String
    var otherLanguage: String?
}


// MARK: English

let english = Texts(
    steps: [
        Step(title: "Drag to Applications",
             body: "In this window, drag **Schnipsel** onto the **Programme** (Applications) folder. Always launch the app from there."),
        Step(title: "Allow the first launch",
             body: """
             Schnipsel doesn’t come from the App Store, so on the first double-click macOS says Apple couldn’t \
             verify the app. Click **Done**.
             Then open **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to \
             Schnipsel. Confirm with your password – you only need to do this once.
             """,
             note: "On macOS 14 Sonoma it’s quicker: right-click Schnipsel → **Open** → **Open**."),
        Step(title: "Allow direct pasting",
             body: """
             Settings open on first launch. Click **Allow…** next to **Accessibility**, choose \
             **Open System Settings** in the dialog and turn Schnipsel on. Without this permission, \
             Schnipsel can only copy, not paste.
             """),
        Step(title: "Get started",
             body: """
             Copy as usual with **⌘C**. **⌘1** shows your history right where you’re typing, and the keys \
             **1–9** (with or without ⌘) paste without formatting. The next page shows what else Schnipsel can do.
             """,
             note: """
             Got a new version? Just replace it in Applications. The Accessibility permission is kept; only \
             step 2 may be needed again.
             """),
    ],
    features: [
        ("character.cursor.ibeam", "At the text cursor",
         "⌘1 opens the history exactly where you’re typing – in Spotlight, Alfred and Raycast too."),
        ("textformat", "Without formatting",
         "Plain text is pasted by default. Hold ⇧ while pasting to keep the formatting."),
        ("arrow.up.and.down", "Grows with you",
         "Scroll down and the list gets bigger. Nothing is deleted automatically."),
        ("magnifyingglass", "Instant search",
         "Just start typing. Case and accents don’t matter."),
        ("eye", "Preview",
         "Space shows the full text, code, images, color values (HEX, RGB, HSL) or files."),
        ("text.viewfinder", "Text in images",
         "Screenshots are read locally and become searchable. ⌥ + number pastes the text instead of the image."),
        ("pin", "Pin",
         "⌘P keeps important things like an address or signature at the top – with a fixed number."),
        ("square.and.arrow.up.on.square", "Drag & drop",
         "Drag an item straight into Mail, Finder or any other app."),
        ("lock", "Private",
         "Everything stays on your Mac. Passwords from password managers are never saved."),
        ("camera.viewfinder", "Screenshots",
         "New screenshots appear in the history automatically – even those saved as files."),
    ],
    tools: [
        ("command", "Actions with ⌘K",
         "For every item: fix, summarize, rephrase or translate with Apple Intelligence – on device."),
        ("person.crop.rectangle", "Lift subject",
         "⌘F in the image preview lifts a person, animal or object off the background."),
        ("square.stack.3d.up", "Paste stack",
         "Select several items with ⇧↑↓, then every ⌘V pastes the next one – ideal for forms."),
        ("qrcode", "To your iPhone",
         "⌘J shows a QR code to scan, ⌘⇧A sends the item via AirDrop."),
        ("timer", "One-time codes",
         "Verification codes appear large with a countdown and delete themselves after two minutes."),
        ("lock", "Touch ID",
         "⌘L locks items. Passwords (opt-in) live in the Keychain and always need Touch ID."),
        ("camera", "iPhone camera",
         "Camera button in the history: scan a document with your iPhone – the text lands in the history right away."),
        ("photo.on.rectangle.angled", "Screenshots",
         "Its own view in the menu bar: all screenshots sorted by topic, searchable by text and content."),
        ("calendar.badge.plus", "Detected data",
         "Dates, addresses, phone numbers and invoices are detected – one click creates the event."),
        ("chart.bar", "Recap",
         "Your personal dashboard: how much you copy, from where, when – and how much typing you save."),
    ],
    shortcuts: [
        ("⌘1", "Open and close the history"),
        ("1 – 9", "Paste item"),
        ("⌥ 1 – 9", "Paste text from an image"),
        ("⇧ 1 – 9", "Paste with formatting"),
        ("↑ ↓   ↩", "Select and paste"),
        ("Space", "Toggle preview"),
        ("Type", "Search"),
        ("⌘P", "Pin or unpin"),
        ("⌫", "Remove item"),
        ("esc", "Back or close"),
    ],
    setupTitle: "Setting up Schnipsel",
    setupSubtitle: "Your clipboard history on ⌘1 – ready in two minutes.",
    featuresTitle: "What Schnipsel does",
    featuresSubtitle: "Everything important at a glance.",
    shortcutsTitle: "Shortcuts in the history",
    toolsTitle: "Tools",
    toolsSubtitle: "More than a history – all on your Mac.",
    footer: "For Macs with Apple silicon or Intel on macOS 14 Sonoma or later  ·  Version \(version)\nEverything stays on your Mac, nothing is uploaded.\nRequired Notice: Copyright 2026 Benjamin Bickhoff\nLicense: https://polyformproject.org/licenses/noncommercial/1.0.0",
    otherLanguage: "Deutsche Anleitung ab Seite 4 →"
)

// MARK: Deutsch

let germanSteps = [
    Step(title: "In „Programme“ ziehen",
         body: "Ziehe **Schnipsel** in diesem Fenster auf den Ordner **Programme**. Starte die App danach immer von dort."),
    Step(title: "Das erste Öffnen erlauben",
         body: """
         Schnipsel kommt nicht aus dem App Store. Beim ersten Doppelklick meldet macOS deshalb, dass Apple \
         die App nicht überprüfen konnte. Klicke auf **Fertig**.
         Öffne dann **Systemeinstellungen → Datenschutz & Sicherheit**, scrolle nach unten und klicke bei \
         Schnipsel auf **Dennoch öffnen**. Bestätige mit deinem Passwort – das ist nur einmal nötig.
         """,
         note: "Unter macOS 14 Sonoma geht es schneller: Rechtsklick auf Schnipsel → **Öffnen** → **Öffnen**."),
    Step(title: "Direktes Einfügen erlauben",
         body: """
         Beim ersten Start öffnen sich die Einstellungen. Klicke bei **Bedienungshilfen** auf **Erlauben …**, \
         wähle im Dialog **Systemeinstellungen öffnen** und schalte Schnipsel ein. Ohne diese Freigabe wird \
         nur kopiert, nicht eingefügt.
         """),
    Step(title: "Loslegen",
         body: """
         Kopiere wie gewohnt mit **⌘C**. Mit **⌘1** erscheint dein Verlauf direkt dort, wo du tippst, und \
         die Tasten **1–9** (auch mit gedrückter ⌘-Taste) fügen ohne Formatierung ein. Was Schnipsel sonst noch kann, steht auf der nächsten Seite.
         """,
         note: """
         Neue Version bekommen? Einfach in „Programme“ ersetzen. Die Freigabe für Bedienungshilfen bleibt \
         erhalten, nur Schritt 2 kann noch einmal nötig sein.
         """),
]

/// Funktionen mit SF-Symbol, Titel und kurzer Erklärung.
let germanFeatures: [(String, String, String)] = [
    ("character.cursor.ibeam", "Am Textcursor",
     "⌘1 öffnet den Verlauf genau dort, wo du gerade tippst – auch in Spotlight, Alfred und Raycast."),
    ("textformat", "Ohne Formatierung",
     "Standardmäßig wird reiner Text eingefügt. Mit ⇧ beim Einfügen bleibt die Formatierung erhalten."),
    ("arrow.up.and.down", "Wächst mit",
     "Scrollst du nach unten, wird die Liste größer. Gelöscht wird nichts automatisch."),
    ("magnifyingglass", "Sofort suchen",
     "Einfach lostippen. Groß- und Kleinschreibung sowie Umlaute spielen keine Rolle."),
    ("eye", "Vorschau",
     "Leertaste zeigt den ganzen Text, Code, Bilder, Farbwerte (HEX, RGB, HSL) oder Dateien."),
    ("text.viewfinder", "Text in Bildern",
     "Screenshots werden lokal gelesen und sind durchsuchbar. ⌥ + Zahl fügt den Text statt des Bildes ein."),
    ("pin", "Anheften",
     "⌘P hält Wichtiges wie Adresse oder Signatur immer oben – mit fester Nummer."),
    ("square.and.arrow.up.on.square", "Ziehen & Ablegen",
     "Ziehe einen Eintrag direkt in Mail, Finder oder jede andere App."),
    ("lock", "Privat",
     "Alles bleibt auf deinem Mac. Passwörter aus Passwortmanagern werden nie gespeichert."),
    ("camera.viewfinder", "Bildschirmfotos",
     "Neue Screenshots erscheinen automatisch im Verlauf – auch die, die als Datei gesichert werden."),
]

/// Seite 3: Werkzeuge.
let germanTools: [(String, String, String)] = [
    ("command", "Aktionen mit ⌘K",
     "Für jeden Eintrag: korrigieren, zusammenfassen, umformulieren oder übersetzen mit Apple Intelligence – lokal."),
    ("person.crop.rectangle", "Motiv freistellen",
     "⌘F in der Bildvorschau löst Person, Tier oder Gegenstand vom Hintergrund."),
    ("square.stack.3d.up", "Einfüge-Stapel",
     "Mehrere Einträge mit ⇧↑↓ markieren, dann fügt jedes ⌘V den nächsten ein – ideal für Formulare."),
    ("qrcode", "Aufs iPhone",
     "⌘J zeigt einen QR-Code zum Abfotografieren, ⌘⇧A schickt den Eintrag per AirDrop."),
    ("timer", "Einmalcodes",
     "Bestätigungscodes erscheinen groß mit Countdown und löschen sich nach zwei Minuten selbst."),
    ("lock", "Touch ID",
     "⌘L sperrt Einträge. Passwörter (Opt-in) liegen im Schlüsselbund und brauchen immer Touch ID."),
    ("camera", "iPhone-Kamera",
     "Kamera-Knopf im Verlauf: Dokument mit dem iPhone scannen – der Text landet sofort im Verlauf."),
    ("photo.on.rectangle.angled", "Bildschirmfotos",
     "Eigene Ansicht in der Menüleiste: alle Screenshots nach Thema sortiert, durchsuchbar nach Text und Inhalt."),
    ("calendar.badge.plus", "Erkannte Daten",
     "Termine, Adressen, Telefonnummern und Rechnungen werden erkannt – ein Klick legt den Termin an."),
    ("chart.bar", "Rückblick",
     "Dein persönliches Dashboard: wie viel du kopierst, woher, wann – und wie viel Tippzeit du sparst."),
]

let germanShortcuts: [(String, String)] = [
    ("⌘1", "Verlauf öffnen und schließen"),
    ("1 – 9", "Eintrag einfügen"),
    ("⌥ 1 – 9", "Text aus einem Bild einfügen"),
    ("⇧ 1 – 9", "Mit Formatierung einfügen"),
    ("↑ ↓   ↩", "Auswählen und einfügen"),
    ("Leertaste", "Vorschau ein und aus"),
    ("Tippen", "Suchen"),
    ("⌘P", "Anheften oder lösen"),
    ("⌫", "Eintrag entfernen"),
    ("esc", "Zurück oder schließen"),
]


let german = Texts(
    steps: germanSteps, features: germanFeatures, tools: germanTools, shortcuts: germanShortcuts,
    setupTitle: "So richtest du Schnipsel ein",
    setupSubtitle: "Dein Zwischenablage-Verlauf auf ⌘1 – in zwei Minuten startklar.",
    featuresTitle: "Was Schnipsel kann",
    featuresSubtitle: "Alles Wichtige auf einen Blick.",
    shortcutsTitle: "Tastenkürzel im Verlauf",
    toolsTitle: "Werkzeuge",
    toolsSubtitle: "Mehr als ein Verlauf – alles lokal auf deinem Mac.",
    footer: "Für Macs mit Apple-Chip oder Intel ab macOS 14 Sonoma  ·  Version \(version)\nAlles bleibt auf deinem Mac, nichts wird hochgeladen.\nRequired Notice: Copyright 2026 Benjamin Bickhoff\nLizenz: https://polyformproject.org/licenses/noncommercial/1.0.0"
)

func style(_ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor, lineSpacing: CGFloat = 0) -> [NSAttributedString.Key: Any] {
    let paragraph = NSMutableParagraphStyle()
    paragraph.lineSpacing = lineSpacing
    paragraph.paragraphSpacing = lineSpacing * 2
    return [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color, .paragraphStyle: paragraph]
}

/// Text, in dem `**so**` markierte Stellen fett gesetzt werden.
func rich(_ text: String, size: CGFloat = 12, color: NSColor = ink) -> NSAttributedString {
    let result = NSMutableAttributedString()
    for (index, part) in text.components(separatedBy: "**").enumerated() {
        result.append(NSAttributedString(string: part,
                                         attributes: style(size, index % 2 == 1 ? .semibold : .regular, color, lineSpacing: 3.5)))
    }
    return result
}

func height(of text: NSAttributedString, width: CGFloat) -> CGFloat {
    ceil(text.boundingRect(with: NSSize(width: width, height: 2000), options: [.usesLineFragmentOrigin, .usesFontLeading]).height)
}

@discardableResult
func draw(_ text: NSAttributedString, x: CGFloat, y: CGFloat, width: CGFloat) -> CGFloat {
    let textHeight = height(of: text, width: width)
    text.draw(with: NSRect(x: x, y: y, width: width, height: textHeight), options: [.usesLineFragmentOrigin, .usesFontLeading])
    return textHeight
}

func symbol(_ name: String, in rect: NSRect, color: NSColor) {
    let configuration = NSImage.SymbolConfiguration(pointSize: rect.height * 0.5, weight: .semibold)
    guard let base = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
        .withSymbolConfiguration(configuration) else { return }
    // Symbole sind Vorlagenbilder. PDF kann nicht per Überblenden einfärben,
    // deshalb erst in ein Bitmap (4-fach) zeichnen und dort färben.
    let scale: CGFloat = 4
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(base.size.width * scale),
                               pixelsHigh: Int(base.size.height * scale), bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = base.size
    let previous = NSGraphicsContext.current
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let bounds = NSRect(origin: .zero, size: base.size)
    base.draw(in: bounds)
    color.set()
    bounds.fill(using: .sourceAtop)
    NSGraphicsContext.current = previous
    let tinted = NSImage(size: base.size)
    tinted.addRepresentation(rep)
    let size = base.size
    tinted.draw(in: NSRect(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2, width: size.width, height: size.height),
                from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
}

func header(title: String, subtitle: String) -> CGFloat {
    let y: CGFloat = 58
    icon?.draw(in: NSRect(x: margin - 10, y: y - 10, width: 92, height: 92), from: .zero,
               operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    draw(NSAttributedString(string: title, attributes: style(25, .bold, ink)), x: margin + 96, y: y + 10, width: 400)
    draw(NSAttributedString(string: subtitle, attributes: style(13, .regular, muted)), x: margin + 96, y: y + 46, width: 400)
    return y + 124
}

func footer(_ pageNumber: Int, _ t: Texts) {
    let footerY = page.height - 88
    NSColor(white: 0.88, alpha: 1).setFill()
    NSRect(x: margin, y: footerY, width: page.width - 2 * margin, height: 0.5).fill()
    draw(NSAttributedString(string: t.footer,
                            attributes: style(9.5, .regular, muted, lineSpacing: 2)),
         x: margin, y: footerY + 12, width: page.width - 2 * margin - 40)
    let number = NSAttributedString(string: "\(pageNumber) / 3", attributes: style(9.5, .medium, muted))
    number.draw(at: NSPoint(x: page.width - margin - number.size().width, y: footerY + 12))
}

var box = page
guard let context = CGContext(output as CFURL, mediaBox: &box, [
    kCGPDFContextTitle: "Schnipsel – Setup Guide · Anleitung",
    kCGPDFContextCreator: "Schnipsel",
] as CFDictionary) else { fatalError("PDF konnte nicht angelegt werden") }

func beginPage() {
    context.beginPDFPage(nil)
    // Von oben nach unten zeichnen.
    context.translateBy(x: 0, y: page.height)
    context.scaleBy(x: 1, y: -1)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
}

func drawGuide(_ t: Texts) {
    // MARK: Seite 1 – Einrichtung

    beginPage()
    var y = header(title: t.setupTitle, subtitle: t.setupSubtitle)
    if let otherLanguage = t.otherLanguage {
        draw(NSAttributedString(string: otherLanguage, attributes: style(11, .semibold, accent)), x: margin + 96, y: 58 + 70, width: 400)
    }
    let textX = margin + 42
    let textWidth = page.width - textX - margin
    for (index, step) in t.steps.enumerated() {
        let badge = NSRect(x: margin, y: y, width: 26, height: 26)
        accent.setFill()
        NSBezierPath(ovalIn: badge).fill()
        let digit = NSAttributedString(string: "\(index + 1)", attributes: style(13, .bold, .white))
        let digitSize = digit.size()
        digit.draw(at: NSPoint(x: badge.midX - digitSize.width / 2, y: badge.midY - digitSize.height / 2))

        var offset = y + 3
        offset += draw(NSAttributedString(string: step.title, attributes: style(15, .semibold, ink)), x: textX, y: offset, width: textWidth)
        offset += 6
        offset += draw(rich(step.body), x: textX, y: offset, width: textWidth)
        if let note = step.note {
            offset += 10
            let noteText = rich(note, size: 11, color: muted)
            let noteBox = NSRect(x: textX, y: offset, width: textWidth, height: height(of: noteText, width: textWidth - 24) + 16)
            tile.setFill()
            NSBezierPath(roundedRect: noteBox, xRadius: 8, yRadius: 8).fill()
            draw(noteText, x: textX + 12, y: noteBox.minY + 8, width: textWidth - 24)
            offset += noteBox.height
        }
        y = offset + 28
    }
    footer(1, t)
    context.endPDFPage()

    // MARK: Seite 2 – Funktionen

    beginPage()
    y = header(title: t.featuresTitle, subtitle: t.featuresSubtitle)
    y -= 14
    let columnGap: CGFloat = 22
    let columnWidth = (page.width - 2 * margin - columnGap) / 2
    var rowHeights: [CGFloat] = []
    for row in stride(from: 0, to: t.features.count, by: 2) {
        var tallest: CGFloat = 0
        for column in 0..<2 where row + column < t.features.count {
            let (name, title, body) = t.features[row + column]
            let x = margin + CGFloat(column) * (columnWidth + columnGap)
            let iconBox = NSRect(x: x, y: y, width: 30, height: 30)
            accent.withAlphaComponent(0.12).setFill()
            NSBezierPath(roundedRect: iconBox, xRadius: 8, yRadius: 8).fill()
            symbol(name, in: iconBox, color: accent)
            let textLeft = x + 42
            let width = columnWidth - 42
            var offset = y + 1
            offset += draw(NSAttributedString(string: title, attributes: style(12.5, .semibold, ink)), x: textLeft, y: offset, width: width)
            offset += 2
            offset += draw(NSAttributedString(string: body, attributes: style(10.5, .regular, muted, lineSpacing: 2)),
                           x: textLeft, y: offset, width: width)
            tallest = max(tallest, offset - y)
        }
        rowHeights.append(tallest)
        y += tallest + 18
    }

    // Tastenübersicht
    y += 4
    draw(NSAttributedString(string: t.shortcutsTitle, attributes: style(13, .semibold, ink)), x: margin, y: y, width: 300)
    y += 26
    let tableColumnWidth = (page.width - 2 * margin - columnGap) / 2
    for (index, (keys, action)) in t.shortcuts.enumerated() {
        let column = index < 5 ? 0 : 1
        let row = index < 5 ? index : index - 5
        let x = margin + CGFloat(column) * (tableColumnWidth + columnGap)
        let rowY = y + CGFloat(row) * 24
        let keyText = NSAttributedString(string: keys, attributes: style(10.5, .semibold, ink))
        let keyBox = NSRect(x: x, y: rowY, width: max(30, keyText.size().width + 14), height: 19)
        tile.setFill()
        NSBezierPath(roundedRect: keyBox, xRadius: 5, yRadius: 5).fill()
        NSColor(white: 0.85, alpha: 1).setStroke()
        let outline = NSBezierPath(roundedRect: keyBox.insetBy(dx: 0.25, dy: 0.25), xRadius: 5, yRadius: 5)
        outline.lineWidth = 0.5
        outline.stroke()
        keyText.draw(at: NSPoint(x: keyBox.midX - keyText.size().width / 2, y: keyBox.midY - keyText.size().height / 2))
        NSAttributedString(string: action, attributes: style(10.5, .regular, muted))
            .draw(at: NSPoint(x: x + 84, y: rowY + 2))
    }
    footer(2, t)
    context.endPDFPage()

    // MARK: Seite 3 – Werkzeuge

    beginPage()
    y = header(title: t.toolsTitle, subtitle: t.toolsSubtitle)
    y -= 14
    for row in stride(from: 0, to: t.tools.count, by: 2) {
        var tallest: CGFloat = 0
        for column in 0..<2 where row + column < t.tools.count {
            let (name, title, body) = t.tools[row + column]
            let x = margin + CGFloat(column) * (columnWidth + columnGap)
            let iconBox = NSRect(x: x, y: y, width: 30, height: 30)
            accent.withAlphaComponent(0.12).setFill()
            NSBezierPath(roundedRect: iconBox, xRadius: 8, yRadius: 8).fill()
            symbol(name, in: iconBox, color: accent)
            var offset = y + 1
            offset += draw(NSAttributedString(string: title, attributes: style(12.5, .semibold, ink)), x: x + 42, y: offset, width: columnWidth - 42)
            offset += 2
            offset += draw(NSAttributedString(string: body, attributes: style(10.5, .regular, muted, lineSpacing: 2)),
                           x: x + 42, y: offset, width: columnWidth - 42)
            tallest = max(tallest, offset - y)
        }
        y += tallest + 18
    }
    footer(3, t)
    context.endPDFPage()
}

drawGuide(english)
drawGuide(german)
context.closePDF()
