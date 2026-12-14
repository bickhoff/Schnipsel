import AppKit

// Zeichnet das Vorschaubild, das GitHub, LinkedIn und Co. beim Teilen eines Links zeigen
// (1280 × 640, Settings → Social preview).
// Aufruf: swift make_social_preview.swift <ziel.png> <icon.png> <bildschirmfoto>
let arguments = CommandLine.arguments
let output = URL(fileURLWithPath: arguments[1])
let icon = NSImage(contentsOf: URL(fileURLWithPath: arguments[2]))
let screenshot = NSImage(contentsOf: URL(fileURLWithPath: arguments[3]))

let size = NSSize(width: 1280, height: 640)
let ink = NSColor(white: 0.1, alpha: 1)
let muted = NSColor(white: 0.4, alpha: 1)
let accent = NSColor(calibratedRed: 0.0, green: 0.48, blue: 1.0, alpha: 1)

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
let base = NSGraphicsContext(bitmapImageRep: rep)!
// Von oben nach unten zeichnen.
base.cgContext.translateBy(x: 0, y: size.height)
base.cgContext.scaleBy(x: 1, y: -1)
NSGraphicsContext.current = NSGraphicsContext(cgContext: base.cgContext, flipped: true)

let all = NSRect(origin: .zero, size: size)
NSGradient(starting: NSColor(calibratedRed: 0.985, green: 0.988, blue: 0.995, alpha: 1),
           ending: NSColor(calibratedRed: 0.90, green: 0.92, blue: 0.96, alpha: 1))!.draw(in: all, angle: 90)
func glow(_ center: NSPoint, _ radius: CGFloat, _ color: NSColor) {
    NSGradient(colors: [color, color.withAlphaComponent(0)])!
        .draw(fromCenter: center, radius: 0, toCenter: center, radius: radius, options: [])
}
glow(NSPoint(x: 150, y: 560), 420, NSColor(calibratedRed: 0.55, green: 0.75, blue: 1, alpha: 0.30))
glow(NSPoint(x: 1150, y: 80), 420, NSColor(calibratedRed: 1, green: 0.78, blue: 0.55, alpha: 0.25))

func text(_ string: String, size: CGFloat, weight: NSFont.Weight, color: NSColor, at point: NSPoint) {
    NSAttributedString(string: string, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight),
                                                    .foregroundColor: color]).draw(at: point)
}

// Links: Icon, Name, Versprechen.
icon?.draw(in: NSRect(x: 72, y: 150, width: 150, height: 150), from: .zero, operation: .sourceOver,
           fraction: 1, respectFlipped: true, hints: nil)
text("Schnipsel", size: 72, weight: .bold, color: ink, at: NSPoint(x: 80, y: 318))
text("Your clipboard history on ⌘1.", size: 30, weight: .medium, color: ink, at: NSPoint(x: 82, y: 412))
text("Paste without formatting, right at your cursor.", size: 22, weight: .regular, color: muted, at: NSPoint(x: 82, y: 456))
text("Native macOS  ·  Private  ·  Free for personal use", size: 19, weight: .semibold, color: accent, at: NSPoint(x: 82, y: 510))

// Rechts: das Panel, angeschnitten wie ein Blick auf den Bildschirm.
if let screenshot {
    let width: CGFloat = 600
    let height = width * screenshot.size.height / screenshot.size.width
    let frame = NSRect(x: 660, y: (size.height - height) / 2, width: width, height: height)
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.18)
    shadow.shadowBlurRadius = 40
    shadow.shadowOffset = NSSize(width: 0, height: -12)
    NSGraphicsContext.saveGraphicsState()
    shadow.set()
    NSColor.white.setFill()
    NSBezierPath(roundedRect: frame, xRadius: 28, yRadius: 28).fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(roundedRect: frame, xRadius: 28, yRadius: 28).addClip()
    screenshot.draw(in: frame, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    NSGraphicsContext.restoreGraphicsState()
}

NSGraphicsContext.restoreGraphicsState()
try rep.representation(using: .png, properties: [:])!.write(to: output)
