import CoreGraphics
import Foundation
import ImageIO
import Vision

/// Eine erkannte Textzeile. `box` ist relativ zum Bild (0…1), Ursprung oben links.
public struct RecognizedLine: Equatable, Sendable {
    public let text: String
    public let box: CGRect

    public init(text: String, box: CGRect) {
        self.text = text
        self.box = box
    }
}

/// Erkennt Text in Bildern, vollständig auf dem Gerät (Live Text).
/// Dauert je nach Bild einige Zehntelsekunden, also nur im Hintergrund aufrufen.
public enum TextRecognizer {
    public static func recognize(imageData: Data) -> String {
        guard let image = image(from: CGImageSourceCreateWithData(imageData as CFData, nil)) else { return "" }
        return recognize(image)
    }

    public static func recognize(imageAt url: URL) -> String {
        guard let image = image(from: CGImageSourceCreateWithURL(url as CFURL, nil)) else { return "" }
        return recognize(image)
    }

    public static func recognize(_ image: CGImage) -> String {
        recognizeLines(image).map(\.text).joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func recognizeLines(imageAt url: URL) -> [RecognizedLine] {
        guard let image = image(from: CGImageSourceCreateWithURL(url as CFURL, nil)) else { return [] }
        return recognizeLines(image)
    }

    /// Zeilen mit ihrer Lage im Bild, von oben nach unten.
    public static func recognizeLines(_ image: CGImage) -> [RecognizedLine] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.recognitionLanguages = ["de-DE", "en-US"]
        do {
            try VNImageRequestHandler(cgImage: image).perform([request])
        } catch {
            return []
        }
        return (request.results ?? []).compactMap { observation in
            guard let candidate = observation.topCandidates(1).first else { return nil }
            // Vision zählt von unten links.
            let box = observation.boundingBox
            return RecognizedLine(text: candidate.string,
                                  box: CGRect(x: box.minX, y: 1 - box.maxY, width: box.width, height: box.height))
        }
    }

    private static func image(from source: CGImageSource?) -> CGImage? {
        guard let source else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}
