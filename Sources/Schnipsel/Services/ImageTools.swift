import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins
import Vision

enum ImageTools {
    /// Stellt das Motiv frei (Personen, Tiere, Gegenstände) – wie „Motiv kopieren“ in Fotos. Läuft lokal.
    static func liftSubject(from data: Data) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: image)
        guard (try? handler.perform([request])) != nil, let result = request.results?.first,
              let buffer = try? result.generateMaskedImage(ofInstances: result.allInstances, from: handler,
                                                            croppedToInstancesExtent: true) else { return nil }
        let masked = CIImage(cvPixelBuffer: buffer)
        guard let output = CIContext().createCGImage(masked, from: masked.extent) else { return nil }
        return NSBitmapImageRep(cgImage: output).representation(using: .png, properties: [:])
    }

    /// QR-Code zum Abfotografieren mit dem iPhone.
    static func qrCode(for text: String) -> NSImage? {
        let data = Data(text.utf8)
        guard data.count <= 2_000 else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = data
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 12, y: 12)),
              let image = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return NSImage(cgImage: image, size: NSSize(width: output.extent.width / 2, height: output.extent.height / 2))
    }

    /// Ein Termin als .ics-Datei – Kalender fragt dann selbst, in welchen Kalender er soll.
    static func calendarFile(title: String, start: Date, duration: TimeInterval) -> URL? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        let end = start.addingTimeInterval(duration > 0 ? duration : 3600)
        let summary = title.replacingOccurrences(of: "\n", with: " ").prefix(120)
        let content = [
            "BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Schnipsel//DE", "BEGIN:VEVENT",
            "UID:\(UUID().uuidString)", "DTSTAMP:\(formatter.string(from: Date()))",
            "DTSTART:\(formatter.string(from: start))", "DTEND:\(formatter.string(from: end))",
            "SUMMARY:\(summary)", "END:VEVENT", "END:VCALENDAR",
        ].joined(separator: "\r\n")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Schnipsel-Termin.ics")
        return (try? content.write(to: url, atomically: true, encoding: .utf8)) != nil ? url : nil
    }
}
