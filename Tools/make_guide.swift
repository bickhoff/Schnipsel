import AppKit

// Zeichnet die einseitige Anleitung, die im DMG liegt.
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

struct Step {
    let title: String
    let body: String
    var note: String?
}

let steps = [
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
         Kopiere wie gewohnt mit **⌘C**. **⌘1** öffnet deinen Verlauf direkt am Textcursor, die Tasten \
         **1–9** fügen ohne Formatierung ein. **Tippen** sucht, die **Leertaste** zeigt eine große Vorschau, \
         **⌘P** heftet an. Scrollst du, wächst die Liste mit – gelöscht wird nichts. Einträge lassen sich auch \
         in andere Apps ziehen, und Text in Bildern ist mit **⌥ + Zahl** als Text einfügbar.
         """,
         note: """
         Neue Version bekommen? Einfach in „Programme“ ersetzen. Die Freigabe für Bedienungshilfen bleibt \
         erhalten, nur Schritt 2 kann noch einmal nötig sein.
         """),
]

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

var box = page
guard let context = CGContext(output as CFURL, mediaBox: &box, [
    kCGPDFContextTitle: "So richtest du Schnipsel ein",
    kCGPDFContextCreator: "Schnipsel",
] as CFDictionary) else { fatalError("PDF konnte nicht angelegt werden") }

context.beginPDFPage(nil)
// Von oben nach unten zeichnen.
context.translateBy(x: 0, y: page.height)
context.scaleBy(x: 1, y: -1)
NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)

// Kopf
var y: CGFloat = 58
icon?.draw(in: NSRect(x: margin - 10, y: y - 10, width: 92, height: 92), from: .zero,
           operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
draw(NSAttributedString(string: "So richtest du Schnipsel ein", attributes: style(25, .bold, ink)),
     x: margin + 96, y: y + 10, width: 400)
draw(NSAttributedString(string: "Dein Zwischenablage-Verlauf auf ⌘1 – in zwei Minuten startklar.",
                        attributes: style(13, .regular, muted)),
     x: margin + 96, y: y + 46, width: 400)
y += 124

// Schritte
let textX = margin + 42
let textWidth = page.width - textX - margin
for (index, step) in steps.enumerated() {
    let badge = NSRect(x: margin, y: y, width: 26, height: 26)
    accent.setFill()
    NSBezierPath(ovalIn: badge).fill()
    let digit = NSAttributedString(string: "\(index + 1)", attributes: style(13, .bold, .white))
    let digitSize = digit.size()
    digit.draw(at: NSPoint(x: badge.midX - digitSize.width / 2, y: badge.midY - digitSize.height / 2))

    var offset = y + 3
    offset += draw(NSAttributedString(string: step.title, attributes: style(15, .semibold, ink)),
                   x: textX, y: offset, width: textWidth)
    offset += 6
    offset += draw(rich(step.body), x: textX, y: offset, width: textWidth)

    if let note = step.note {
        offset += 10
        let noteText = rich(note, size: 11, color: muted)
        let noteBox = NSRect(x: textX, y: offset, width: textWidth, height: height(of: noteText, width: textWidth - 24) + 16)
        NSColor(white: 0.955, alpha: 1).setFill()
        NSBezierPath(roundedRect: noteBox, xRadius: 8, yRadius: 8).fill()
        draw(noteText, x: textX + 12, y: noteBox.minY + 8, width: textWidth - 24)
        offset += noteBox.height
    }
    y = offset + 28
}

// Fuß
let footerY = page.height - 64
NSColor(white: 0.88, alpha: 1).setFill()
NSRect(x: margin, y: footerY, width: page.width - 2 * margin, height: 0.5).fill()
draw(NSAttributedString(string: "Für Macs mit Apple-Chip oder Intel ab macOS 14 Sonoma  ·  Version \(version)\nAlles bleibt auf deinem Mac, nichts wird hochgeladen.",
                        attributes: style(9.5, .regular, muted, lineSpacing: 2)),
     x: margin, y: footerY + 12, width: page.width - 2 * margin)

context.endPDFPage()
context.closePDF()
