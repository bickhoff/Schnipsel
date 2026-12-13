import AppKit

// Zeichnet das App-Icon in allen Größen: helle Grundfläche, eine Liste aus Karten,
// die vorderste mit der Taste „1“ in Systemblau.
let output = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

/// Annäherung an die macOS-Iconform (Superellipse).
func squircle(_ rect: NSRect) -> NSBezierPath {
    let path = NSBezierPath()
    let steps = 360
    for step in 0..<steps {
        let angle = CGFloat(step) / CGFloat(steps) * 2 * .pi
        let c = cos(angle), s = sin(angle)
        let point = NSPoint(x: rect.midX + rect.width / 2 * copysign(pow(abs(c), 0.4), c),
                            y: rect.midY + rect.height / 2 * copysign(pow(abs(s), 0.4), s))
        step == 0 ? path.move(to: point) : path.line(to: point)
    }
    path.close()
    return path
}

func draw(pixels: Int) -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                                  bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                  colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let scale = CGFloat(pixels) / 1024
    NSGraphicsContext.current!.cgContext.scaleBy(x: scale, y: scale)

    func shadow(_ alpha: CGFloat, blur: CGFloat, y: CGFloat) {
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(alpha)
        shadow.shadowBlurRadius = blur * scale
        shadow.shadowOffset = NSSize(width: 0, height: y * scale)
        shadow.set()
    }

    // Grundfläche
    let base = squircle(NSRect(x: 100, y: 100, width: 824, height: 824))
    NSGraphicsContext.saveGraphicsState()
    shadow(0.28, blur: 24, y: -10)
    NSColor.white.setFill()
    base.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting: .white, ending: NSColor(calibratedRed: 0.87, green: 0.88, blue: 0.91, alpha: 1))!
        .draw(in: base, angle: -90)
    NSColor.black.withAlphaComponent(0.06).setStroke()
    base.lineWidth = 2
    base.stroke()

    func card(_ rect: NSRect, radius: CGFloat, white: CGFloat, shadowAlpha: CGFloat) {
        let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        NSGraphicsContext.saveGraphicsState()
        shadow(shadowAlpha, blur: 30, y: -12)
        NSColor(white: white, alpha: 1).setFill()
        path.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSColor.black.withAlphaComponent(0.05).setStroke()
        path.lineWidth = 1.5
        path.stroke()
    }

    func line(_ rect: NSRect, white: CGFloat) {
        NSColor(white: white, alpha: 1).setFill()
        NSBezierPath(roundedRect: rect, xRadius: rect.height / 2, yRadius: rect.height / 2).fill()
    }

    // Ältere Einträge: kleiner, weiter hinten.
    card(NSRect(x: 300, y: 664, width: 424, height: 96), radius: 34, white: 0.965, shadowAlpha: 0.07)
    line(NSRect(x: 344, y: 702, width: 300, height: 20), white: 0.89)
    card(NSRect(x: 250, y: 500, width: 524, height: 140), radius: 44, white: 0.98, shadowAlpha: 0.1)
    line(NSRect(x: 296, y: 562, width: 380, height: 24), white: 0.87)

    // Der neueste Eintrag mit Taste „1“.
    card(NSRect(x: 196, y: 250, width: 632, height: 220), radius: 56, white: 1, shadowAlpha: 0.16)
    let key = NSRect(x: 240, y: 294, width: 132, height: 132)
    let keyPath = NSBezierPath(roundedRect: key, xRadius: 34, yRadius: 34)
    NSGradient(starting: NSColor(calibratedRed: 0.24, green: 0.6, blue: 1, alpha: 1),
               ending: NSColor(calibratedRed: 0.0, green: 0.45, blue: 0.98, alpha: 1))!.draw(in: keyPath, angle: -90)
    let font = NSFont.systemFont(ofSize: 92, weight: .bold)
    let rounded = font.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: 92) } ?? font
    let digit = NSAttributedString(string: "1", attributes: [.font: rounded, .foregroundColor: NSColor.white])
    let size = digit.size()
    digit.draw(at: NSPoint(x: key.midX - size.width / 2, y: key.midY - size.height / 2 + 2))
    line(NSRect(x: 410, y: 378, width: 350, height: 30), white: 0.78)
    line(NSRect(x: 410, y: 318, width: 230, height: 24), white: 0.87)

    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    try draw(pixels: size).write(to: output.appendingPathComponent("icon_\(size)x\(size).png"))
    try draw(pixels: size * 2).write(to: output.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
