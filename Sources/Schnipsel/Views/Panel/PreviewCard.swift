import AppKit
import SchnipselCore
import SwiftUI

/// Große Vorschau (Leertaste). Sie wächst aus der gewählten Zeile heraus.
struct PreviewCard: View {
    let item: ClipItem
    let text: String
    let image: NSImage?
    var lines: [RecognizedLine]? = []
    var isRecognizing = false
    var isLifted = false
    var perform: (ClipAction) -> Void = { _ in }

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let dark = colorScheme == .dark
        let shape = RoundedRectangle(cornerRadius: Metrics.rowRadius, style: .continuous)
        VStack(alignment: .leading, spacing: 12) {
            header
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(16)
        .background(shape.fill(Color.white.opacity(dark ? 0.08 : 0.62)))
        .overlay(shape.strokeBorder(Color.white.opacity(dark ? 0.16 : 0.95), lineWidth: 1))
        .shadow(color: .black.opacity(dark ? 0.32 : 0.1), radius: 14, y: 6)
        .padding(.horizontal, Metrics.inset)
        .padding(.vertical, 4)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Glyph(item: item, thumbnailURL: nil, isLifted: false, isPasting: false)
                .scaleEffect(0.8)
                .frame(width: 30, height: 30)
            VStack(alignment: .leading, spacing: 1) {
                Text(kindLabel)
                    .font(.system(size: 13, weight: .semibold))
                MetaLine(item: item)
            }
            Spacer()
        }
    }

    @ViewBuilder
    private var content: some View {
        switch item.kind {
        case .image:
            if isLifted, let image {
                LiftedImage(image: image)
            } else {
                ImageDetail(image: image, recognizedText: text, lines: lines, isRecognizing: isRecognizing)
                    .id(item.id)
            }
        case .color:
            ColorDetail(hex: item.text.trimmingCharacters(in: .whitespacesAndNewlines))
        case .files:
            FilesDetail(paths: item.filePaths)
        case .link:
            VStack(alignment: .leading, spacing: 6) {
                Text(item.text)
                    .font(.system(size: 15, weight: .medium))
                    .textSelection(.enabled)
                    .lineLimit(6)
                if let host = URL(string: item.text)?.host() {
                    Label(host, systemImage: "globe")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
        case .text, .code:
            VStack(alignment: .leading, spacing: 10) {
                if let result = item.mathResult {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("= " + MathExpression.format(result))
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.accentColor)
                            .textSelection(.enabled)
                        Text("⌥↩ fügt das Ergebnis ein")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                let chips = DetectedData.detect(in: text)
                if !chips.isEmpty {
                    DataChips(chips: chips, title: item.preview, perform: perform)
                }
                textBody
            }
        }
    }

    private var textBody: some View {
            Scrolling {
                Text(text)
                    .font(item.kind == .code ? .system(size: 12, design: .monospaced) : .system(size: 13))
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
    }

    private var kindLabel: String {
        switch item.kind {
        case .text, .code:
            let words = text.split(whereSeparator: \.isWhitespace).count
            let lines = text.split(whereSeparator: \.isNewline).count
            let label = item.kind == .code ? String(localized: "Code") : String(localized: "Text")
            // Bei sehr langen Texten liegt nur der Anfang vor, dann keine Wörter zählen.
            guard item.characterCount <= text.count else { return label }
            let lineCount = lines == 1 ? String(localized: "1 Zeile") : String(localized: "\(lines.formatted()) Zeilen")
            return String(localized: "\(label) · \(words.formatted()) Wörter · \(lineCount)")
        case .link: return String(localized: "Link")
        case .color: return String(localized: "Farbe")
        case .image: return String(localized: "Bild")
        case .files: return item.filePaths.count == 1 ? String(localized: "Datei") : String(localized: "\(item.filePaths.count) Dateien")
        }
    }
}

/// In Standbildern gibt es kein Scrollen.
private struct Scrolling<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.isSnapshot) private var isSnapshot

    var body: some View {
        if isSnapshot {
            content
        } else {
            ScrollView { content }.scrollIndicators(.automatic)
        }
    }
}

/// Bild mit Scan-Animation: Ein Strahl fährt über das Bild, jede erkannte Zeile leuchtet auf,
/// sobald er sie erreicht. Danach tritt das Bild zurück und nur der Text bleibt hell, wie bei Live Text.
private struct ImageDetail: View {
    let image: NSImage?
    let recognizedText: String
    /// `nil`, solange die Lage der Zeilen noch ermittelt wird.
    let lines: [RecognizedLine]?
    let isRecognizing: Bool

    @State private var scanStart: Date?
    @State private var isDone = false
    /// In Standbildern gibt es keine Animation, dort gilt sie als abgeschlossen.
    private var finished: Bool { isDone || isSnapshot }
    @Environment(\.isSnapshot) private var isSnapshot

    private static let sweep: TimeInterval = 1.2
    private var hasText: Bool { !recognizedText.isEmpty || isRecognizing }
    private var shownLines: [String] {
        if let lines, !lines.isEmpty { return lines.map(\.text) }
        return recognizedText.split(separator: "\n").map(String.init)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .overlay {
                        if hasText {
                            GeometryReader { geometry in
                                scanOverlay(size: geometry.size)
                            }
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            if hasText {
                recognizedTextList
            }
        }
        .onAppear {
            scanStart = Date()
        }
        // Sind die Zeilen da und ist der Strahl durch, endet die Animation.
        .task(id: lines?.count ?? -1) {
            guard lines != nil, let scanStart else { return }
            let remaining = max(0, Self.sweep + 0.15 - Date().timeIntervalSince(scanStart))
            try? await Task.sleep(for: .seconds(remaining))
            withAnimation(.smooth(duration: 0.35)) { isDone = true }
        }
    }

    private func scanOverlay(size: CGSize) -> some View {
        TimelineView(.animation(minimumInterval: nil, paused: finished)) { context in
            let elapsed = scanStart.map { context.date.timeIntervalSince($0) } ?? 0
            let progress = isSnapshot ? 1.2 : elapsed / Self.sweep
            // Solange die Zeilen fehlen, fährt der Strahl weiter hin und her.
            let beam = lines == nil ? progress.truncatingRemainder(dividingBy: 1) : min(progress, 1.1)

            ZStack(alignment: .topLeading) {
                if finished {
                    // Bild abdunkeln, die Textzeilen ausgespart.
                    Color.black.opacity(0.32)
                        .overlay {
                            ForEach(Array((lines ?? []).enumerated()), id: \.offset) { _, line in
                                let rect = frame(of: line, in: size)
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .frame(width: rect.width, height: rect.height)
                                    .position(x: rect.midX, y: rect.midY)
                                    .blendMode(.destinationOut)
                            }
                        }
                        .compositingGroup()
                        .transition(.opacity)
                }

                ForEach(Array((lines ?? []).enumerated()), id: \.offset) { _, line in
                    let rect = frame(of: line, in: size)
                    let isRevealed = progress >= Double(line.box.midY)
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(Color.accentColor.opacity(finished ? 0 : 0.22))
                        .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .strokeBorder(finished ? Color.white.opacity(0.9) : Color.accentColor, lineWidth: 1.5))
                        .shadow(color: (finished ? Color.white : Color.accentColor).opacity(0.8), radius: 6)
                        .frame(width: rect.width, height: rect.height)
                        .scaleEffect(isRevealed ? 1 : 0.8)
                        .opacity(isRevealed ? 1 : 0)
                        .animation(.spring(duration: 0.3, bounce: 0.25), value: isRevealed)
                        .position(x: rect.midX, y: rect.midY)
                }

                if !finished && beam < 1.05 {
                    beamView(at: beam * size.height, width: size.width)
                }
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
        }
        .allowsHitTesting(false)
    }

    /// Heller Strahl mit leuchtender Spur dahinter.
    private func beamView(at y: CGFloat, width: CGFloat) -> some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [Color.accentColor.opacity(0), Color.accentColor.opacity(0.4)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 80)
                .offset(y: y - 80)
            Rectangle()
                .fill(LinearGradient(colors: [.clear, .white, .white, .clear], startPoint: .leading, endPoint: .trailing))
                .frame(height: 2.5)
                .shadow(color: .accentColor, radius: 8)
                .shadow(color: .white, radius: 2)
                .offset(y: y - 1)
        }
        .frame(width: width, alignment: .top)
    }

    private func frame(of line: RecognizedLine, in size: CGSize) -> CGRect {
        CGRect(x: line.box.minX * size.width, y: line.box.minY * size.height,
               width: line.box.width * size.width, height: line.box.height * size.height)
            .insetBy(dx: -4, dy: -3)
    }

    private var recognizedTextList: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(finished ? (shownLines.count == 1 ? String(localized: "Erkannter Text · 1 Zeile") : String(localized: "Erkannter Text · \(shownLines.count) Zeilen"))
                           : String(localized: "Text wird erkannt …"),
                  systemImage: "text.viewfinder")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(finished ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.secondary))
                .symbolEffect(.pulse, isActive: !finished)
                .contentTransition(.numericText())
            Scrolling {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(shownLines.enumerated()), id: \.offset) { index, line in
                        Text(line)
                            .font(.system(size: 12))
                            .textSelection(.enabled)
                            .opacity(finished ? 1 : 0)
                            .offset(y: finished ? 0 : 6)
                            .animation(.smooth(duration: 0.3).delay(Double(min(index, 12)) * 0.05), value: finished)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 64)
        }
    }
}

private struct ColorDetail: View {
    let hex: String

    var body: some View {
        if let color = Classifier.hexColor(hex) {
            let swatch = RoundedRectangle(cornerRadius: 16, style: .continuous)
            HStack(alignment: .top, spacing: 20) {
                swatch
                    .fill(Color(red: color.red, green: color.green, blue: color.blue, opacity: color.alpha))
                    .overlay(swatch.strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
                    .frame(width: 150, height: 150)
                    .shadow(color: Color(red: color.red, green: color.green, blue: color.blue).opacity(0.4), radius: 16, y: 6)
                VStack(alignment: .leading, spacing: 12) {
                    value("HEX", hex.uppercased())
                    value("RGB", "\(byte(color.red)), \(byte(color.green)), \(byte(color.blue))")
                    value("HSL", hsl(color.red, color.green, color.blue))
                    if color.alpha < 1 {
                        value(String(localized: "Deckkraft"), "\(Int((color.alpha * 100).rounded())) %")
                    }
                }
                .padding(.top, 6)
            }
        }
    }

    private func value(_ label: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.secondary)
            Text(text)
                .font(.system(size: 14, weight: .medium, design: .monospaced))
                .textSelection(.enabled)
        }
    }

    private func byte(_ value: Double) -> Int { Int((value * 255).rounded()) }

    private func hsl(_ red: Double, _ green: Double, _ blue: Double) -> String {
        let high = max(red, green, blue)
        let low = min(red, green, blue)
        let lightness = (high + low) / 2
        let delta = high - low
        guard delta > 0 else { return "0°, 0 %, \(Int((lightness * 100).rounded())) %" }
        let saturation = delta / (1 - abs(2 * lightness - 1))
        var hue: Double = switch high {
        case red: (green - blue) / delta
        case green: (blue - red) / delta + 2
        default: (red - green) / delta + 4
        }
        hue = (hue * 60).truncatingRemainder(dividingBy: 360)
        if hue < 0 { hue += 360 }
        return "\(Int(hue.rounded()))°, \(Int((saturation * 100).rounded())) %, \(Int((lightness * 100).rounded())) %"
    }
}

private struct FilesDetail: View {
    let paths: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Eine einzelne Datei groß zeigen, wie die Übersicht im Finder: PDF-Seite, Bild, Dokument.
            if paths.count == 1, let path = paths.first {
                FileThumbnail(path: path, size: CGSize(width: 440, height: 210))
                    .frame(maxWidth: .infinity, maxHeight: 210)
            }
            ForEach(paths.prefix(6), id: \.self) { path in
                HStack(spacing: 10) {
                    // Bei mehreren Dateien kleine Vorschauen, bei einer genügt das Icon unter der großen.
                    if paths.count > 1 {
                        FileThumbnail(path: path, size: CGSize(width: 32, height: 32))
                            .frame(width: 32, height: 32)
                    } else if let icon = ImageCache.fileIcon(path: path) {
                        Image(nsImage: icon).resizable().frame(width: 32, height: 32)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text((path as NSString).lastPathComponent)
                            .font(.system(size: 13, weight: .medium))
                        Text((path as NSString).deletingLastPathComponent)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            }
            if paths.count > 6 {
                Text("und \(paths.count - 6) weitere")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// Vorschaubild einer Datei über Quick Look, solange es noch lädt oder es keines gibt: das Finder-Icon.
private struct FileThumbnail: View {
    let path: String
    let size: CGSize

    @State private var thumbnail: NSImage?
    @Environment(\.isSnapshot) private var isSnapshot
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Group {
            if let image = thumbnail ?? (isSnapshot ? FileThumbnails.makeNow(path: path, size: size, scale: 2) : nil) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .shadow(color: .black.opacity(size.height > 64 ? 0.18 : 0), radius: 8, y: 3)
            } else if let icon = ImageCache.fileIcon(path: path) {
                Image(nsImage: icon).resizable().scaledToFit()
                    .frame(maxWidth: min(size.width, 96), maxHeight: min(size.height, 96))
            }
        }
        .task(id: path) {
            guard !isSnapshot else { return }
            thumbnail = await FileThumbnails.make(path: path, size: size, scale: displayScale)
        }
    }
}

/// Erkannte Termine, Adressen, Telefonnummern und Links – ein Klick führt die Aktion aus.
private struct DataChips: View {
    let chips: [DetectedData]
    let title: String
    let perform: (ClipAction) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(Array(chips.enumerated()), id: \.offset) { _, chip in
                    let action = Self.action(for: chip, title: title)
                    Button { perform(action) } label: {
                        Label(chip.text, systemImage: action.symbol)
                            .font(.system(size: 11.5, weight: .medium))
                            .lineLimit(1)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Color.accentColor.opacity(0.13)))
                            .foregroundStyle(Color.accentColor)
                    }
                    .buttonStyle(.plain)
                    .help(action.title)
                }
            }
        }
        .scrollIndicators(.never)
    }

    static func action(for chip: DetectedData, title: String) -> ClipAction {
        switch chip.kind {
        case .date(let date, let duration): .calendar(date, duration, title)
        case .address(let address): .map(address)
        case .phone(let number): .call(number)
        case .link(let url): .open(url)
        }
    }
}

/// Frisch freigestelltes Motiv: auf Schachbrett, mit einmal aufleuchtendem Rand.
private struct LiftedImage: View {
    let image: NSImage
    @State private var glow = false

    var body: some View {
        Image(nsImage: image)
            .resizable()
            .scaledToFit()
            .shadow(color: .white.opacity(glow ? 0.95 : 0), radius: glow ? 14 : 0)
            .shadow(color: Color.accentColor.opacity(glow ? 0.6 : 0), radius: glow ? 24 : 0)
            .scaleEffect(glow ? 1.03 : 0.96)
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Checkerboard().clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous)))
            .onAppear {
                withAnimation(.spring(duration: 0.6, bounce: 0.3)) { glow = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
                    withAnimation(.smooth(duration: 0.8)) { glow = false }
                }
            }
    }
}

private struct Checkerboard: View {
    var body: some View {
        Canvas { context, size in
            let tile: CGFloat = 10
            for row in 0..<Int(size.height / tile) + 1 {
                for column in 0..<Int(size.width / tile) + 1 where (row + column) % 2 == 0 {
                    context.fill(Path(CGRect(x: CGFloat(column) * tile, y: CGFloat(row) * tile, width: tile, height: tile)),
                                 with: .color(.primary.opacity(0.07)))
                }
            }
        }
    }
}
