import AppKit
import ImageIO
import UniformTypeIdentifiers

// Baut das Demo-GIF der README: ein Notizfenster, ⌘1 öffnet Schnipsel am Textcursor,
// „1“ fügt die Adresse ein, danach Suchen und Einfügen mit ↩.
// Die Panel-Bilder stammen aus `Schnipsel --snapshot <ordner>` (demo-liste, demo-suche-N).
// Aufruf: swift make_demo_gif.swift <ziel.gif> <snapshot-ordner> <de|en>
let arguments = CommandLine.arguments
let output = URL(fileURLWithPath: arguments[1])
let frames = URL(fileURLWithPath: arguments[2])
let german = arguments[3] == "de"

struct Texts {
    let title, greeting, lead, address, reply, query: String
}
let texts = german
    ? Texts(title: "Notizen", greeting: "Hallo Anna,", lead: "meine Adresse ist ", address: "Musterstraße 12, 10115 Berlin",
            reply: "Danke für das schnelle Feedback, ich passe die Rechnung morgen an.", query: "dank")
    : Texts(title: "Notes", greeting: "Hi Anna,", lead: "my address is ", address: "1 Infinite Loop, Cupertino, CA 95014",
            reply: "Thanks for the quick feedback, I’ll update the invoice tomorrow.", query: "than")

let size = NSSize(width: 960, height: 790)
let editor = NSRect(x: 40, y: 36, width: 880, height: 718)
let textLeft = editor.minX + 44
let firstLine = editor.minY + 84
let lineHeight: CGFloat = 34
let font = NSFont.systemFont(ofSize: 21)
let ink = NSColor(white: 0.12, alpha: 1)
let accent = NSColor(calibratedRed: 0.0, green: 0.48, blue: 1.0, alpha: 1)
/// Rand um das Panel in den Snapshot-Bildern (Metrics.margin).
let panelMargin: CGFloat = 60

func image(_ name: String) -> NSImage? {
    NSImage(contentsOf: frames.appendingPathComponent(name + ".png"))
}

struct Frame {
    var lines: [String]
    var caret = true
    var panel: NSImage?
    var panelAlpha: CGFloat = 1
    var key: String?
    var duration: Double
}

func width(_ string: String) -> CGFloat {
    NSAttributedString(string: string, attributes: [.font: font]).size().width
}

func render(_ frame: Frame) -> CGImage {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let base = NSGraphicsContext(bitmapImageRep: rep)!
    base.cgContext.translateBy(x: 0, y: size.height)
    base.cgContext.scaleBy(x: 1, y: -1)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: base.cgContext, flipped: true)

    // Schreibtisch und Fenster.
    NSGradient(starting: NSColor(calibratedRed: 0.80, green: 0.86, blue: 0.96, alpha: 1),
               ending: NSColor(calibratedRed: 0.93, green: 0.88, blue: 0.92, alpha: 1))!
        .draw(in: NSRect(origin: .zero, size: size), angle: -60)
    let window = NSBezierPath(roundedRect: editor, xRadius: 14, yRadius: 14)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.18)
    shadow.shadowBlurRadius = 24
    shadow.shadowOffset = NSSize(width: 0, height: -8)
    shadow.set()
    NSColor.white.setFill()
    window.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSColor(white: 0.96, alpha: 1).setFill()
    NSBezierPath(roundedRect: NSRect(x: editor.minX, y: editor.minY, width: editor.width, height: 44), xRadius: 14, yRadius: 14).fill()
    NSRect(x: editor.minX, y: editor.minY + 30, width: editor.width, height: 14).fill()
    NSColor(white: 0.88, alpha: 1).setFill()
    NSRect(x: editor.minX, y: editor.minY + 44, width: editor.width, height: 1).fill()
    for (index, color) in [NSColor.systemRed, .systemYellow, .systemGreen].enumerated() {
        color.setFill()
        NSBezierPath(ovalIn: NSRect(x: editor.minX + 18 + CGFloat(index) * 20, y: editor.minY + 16, width: 12, height: 12)).fill()
    }
    let title = NSAttributedString(string: texts.title, attributes: [.font: NSFont.systemFont(ofSize: 13, weight: .semibold),
                                                                      .foregroundColor: NSColor(white: 0.35, alpha: 1)])
    title.draw(at: NSPoint(x: editor.midX - title.size().width / 2, y: editor.minY + 14))

    // Text und Einfügemarke.
    for (index, line) in frame.lines.enumerated() {
        NSAttributedString(string: line, attributes: [.font: font, .foregroundColor: ink])
            .draw(at: NSPoint(x: textLeft, y: firstLine + CGFloat(index) * lineHeight))
    }
    let caretX = textLeft + width(frame.lines.last ?? "") + 1
    let caretY = firstLine + CGFloat(frame.lines.count - 1) * lineHeight
    if frame.caret && frame.panel == nil {
        accent.setFill()
        NSRect(x: caretX, y: caretY + 2, width: 2, height: 25).fill()
    }

    // Schnipsel erscheint unter der Einfügemarke.
    if let panel = frame.panel {
        let drawn = NSSize(width: panel.size.width / 2, height: panel.size.height / 2)
        let panelX = min(max(caretX - 40, 70), size.width - 600)
        let origin = NSPoint(x: panelX - panelMargin, y: caretY + 34 - panelMargin)
        panel.draw(in: NSRect(origin: origin, size: drawn), from: .zero, operation: .sourceOver,
                   fraction: frame.panelAlpha, respectFlipped: true, hints: nil)
    }

    // Gedrückte Taste, unten mittig.
    if let key = frame.key {
        let label = NSAttributedString(string: key, attributes: [.font: NSFont.systemFont(ofSize: 30, weight: .semibold),
                                                                  .foregroundColor: NSColor.white])
        let box = NSRect(x: size.width / 2 - max(70, label.size().width + 44) / 2, y: size.height - 112,
                         width: max(70, label.size().width + 44), height: 64)
        NSColor.black.withAlphaComponent(0.72).setFill()
        NSBezierPath(roundedRect: box, xRadius: 16, yRadius: 16).fill()
        label.draw(at: NSPoint(x: box.midX - label.size().width / 2, y: box.midY - label.size().height / 2))
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.cgImage!
}

// MARK: Ablauf

let list = image("demo-liste")
var story: [Frame] = []
var lines = [texts.greeting, "", texts.lead]

func blink(_ times: Int) {
    for index in 0..<times * 2 { story.append(Frame(lines: lines, caret: index % 2 == 0, duration: 0.45)) }
}

// 1. ⌘1, dann „1“: die angeheftete Adresse wird eingefügt.
blink(1)
story.append(Frame(lines: lines, key: "⌘ 1", duration: 0.5))
story.append(Frame(lines: lines, panel: list, panelAlpha: 0.5, key: "⌘ 1", duration: 0.06))
story.append(Frame(lines: lines, panel: list, duration: 1.3))
story.append(Frame(lines: lines, panel: list, key: "1", duration: 0.5))
lines[2] += texts.address
lines += ["", ""]
story.append(Frame(lines: lines, key: "1", duration: 0.4))
blink(1)

// 2. ⌘1, tippen zum Suchen, ↩ fügt den Treffer ein.
story.append(Frame(lines: lines, key: "⌘ 1", duration: 0.5))
story.append(Frame(lines: lines, panel: list, panelAlpha: 0.5, key: "⌘ 1", duration: 0.06))
story.append(Frame(lines: lines, panel: list, duration: 0.7))
for length in 1...texts.query.count {
    story.append(Frame(lines: lines, panel: image("demo-suche-\(length)"),
                       key: String(texts.query.prefix(length)), duration: length == texts.query.count ? 0.9 : 0.28))
}
story.append(Frame(lines: lines, panel: image("demo-suche-\(texts.query.count)"), key: "↩", duration: 0.5))
lines[lines.count - 1] = texts.reply
story.append(Frame(lines: lines, key: "↩", duration: 0.4))
blink(3)

// MARK: GIF schreiben

guard let destination = CGImageDestinationCreateWithURL(output as CFURL, UTType.gif.identifier as CFString, story.count, nil) else {
    fatalError("GIF konnte nicht angelegt werden")
}
CGImageDestinationSetProperties(destination, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
for frame in story {
    CGImageDestinationAddImage(destination, render(frame),
                               [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: frame.duration]] as CFDictionary)
}
guard CGImageDestinationFinalize(destination) else { fatalError("GIF konnte nicht geschrieben werden") }
