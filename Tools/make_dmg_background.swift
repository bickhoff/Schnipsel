import AppKit

// Zeichnet den Hintergrund des DMG-Fensters (640 × 440 Punkte), einfach und doppelt aufgelöst.
// Die Symbole liegen bei: App (170, 190), Programme (470, 190), Anleitung (320, 345) – von oben links.
// Aufruf: swift make_dmg_background.swift <ordner>
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

let size = NSSize(width: 640, height: 440)
let accent = NSColor(calibratedRed: 0.0, green: 0.48, blue: 1.0, alpha: 1)
let ink = NSColor(white: 0.11, alpha: 1)
let muted = NSColor(white: 0.45, alpha: 1)

func render(scale: CGFloat) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = size
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = context
    // Von oben nach unten zeichnen, wie Finder die Symbole setzt.
    context.cgContext.translateBy(x: 0, y: size.height)
    context.cgContext.scaleBy(x: 1, y: -1)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context.cgContext, flipped: true)

    let all = NSRect(origin: .zero, size: size)
    NSGradient(starting: NSColor(calibratedRed: 0.985, green: 0.988, blue: 0.995, alpha: 1),
               ending: NSColor(calibratedRed: 0.91, green: 0.925, blue: 0.955, alpha: 1))!.draw(in: all, angle: 90)

    // Weiche Farbflecken wie Licht hinter Glas.
    func glow(_ center: NSPoint, _ radius: CGFloat, _ color: NSColor) {
        NSGradient(colors: [color, color.withAlphaComponent(0)])!
            .draw(fromCenter: center, radius: 0, toCenter: center, radius: radius, options: [])
    }
    glow(NSPoint(x: 90, y: 400), 260, NSColor(calibratedRed: 0.55, green: 0.75, blue: 1, alpha: 0.28))
    glow(NSPoint(x: 590, y: 60), 240, NSColor(calibratedRed: 1, green: 0.78, blue: 0.55, alpha: 0.22))

    func text(_ string: String, size: CGFloat, weight: NSFont.Weight, color: NSColor, y: CGFloat) {
        let attributed = NSAttributedString(string: string, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color,
        ])
        attributed.draw(at: NSPoint(x: (640 - attributed.size().width) / 2, y: y))
    }
    text("Schnipsel", size: 26, weight: .bold, color: ink, y: 34)
    text("Drag Schnipsel to Applications – done.", size: 13, weight: .regular, color: muted, y: 68)
    text("Ziehe Schnipsel auf „Programme“ – fertig.", size: 12, weight: .regular, color: muted.withAlphaComponent(0.75), y: 87)

    // Gestrichelter Bogen von der App zu „Programme“, mit Pfeilspitze.
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: 248, y: 196))
    arrow.curve(to: NSPoint(x: 386, y: 196), controlPoint1: NSPoint(x: 290, y: 160), controlPoint2: NSPoint(x: 344, y: 160))
    arrow.lineWidth = 3
    arrow.lineCapStyle = .round
    arrow.setLineDash([0.1, 9], count: 2, phase: 0)
    accent.setStroke()
    arrow.stroke()
    let head = NSBezierPath()
    head.move(to: NSPoint(x: 376, y: 182))
    head.line(to: NSPoint(x: 390, y: 199))
    head.line(to: NSPoint(x: 369, y: 202))
    head.lineWidth = 3
    head.lineCapStyle = .round
    head.lineJoinStyle = .round
    head.stroke()

    // Trennlinie und Hinweis zur Anleitung.
    NSColor.black.withAlphaComponent(0.07).setFill()
    NSRect(x: 80, y: 268, width: 480, height: 1).fill()
    text("New here? The guide explains everything in two minutes.", size: 11.5, weight: .medium, color: muted, y: 278)
    text("Neu hier? Die Anleitung erklärt alles in zwei Minuten.", size: 11, weight: .regular, color: muted.withAlphaComponent(0.75), y: 294)

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

try render(scale: 1).write(to: folder.appendingPathComponent("background.png"))
try render(scale: 2).write(to: folder.appendingPathComponent("background@2x.png"))
