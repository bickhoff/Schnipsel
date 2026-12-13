import AppKit
import SchnipselCore
import SwiftUI

/// Große Vorschau (Leertaste). Sie wächst aus der gewählten Zeile heraus.
struct PreviewCard: View {
    let item: ClipItem
    let text: String
    let image: NSImage?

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
            ImageDetail(image: image, recognizedText: text)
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
            Scrolling {
                Text(text)
                    .font(item.kind == .code ? .system(size: 12, design: .monospaced) : .system(size: 13))
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var kindLabel: String {
        switch item.kind {
        case .text, .code:
            let words = text.split(whereSeparator: \.isWhitespace).count
            let lines = text.split(whereSeparator: \.isNewline).count
            let label = item.kind == .code ? "Code" : "Text"
            // Bei sehr langen Texten liegt nur der Anfang vor, dann keine Wörter zählen.
            guard item.characterCount <= text.count else { return label }
            return "\(label) · \(words.formatted()) Wörter · \(lines.formatted()) \(lines == 1 ? "Zeile" : "Zeilen")"
        case .link: return "Link"
        case .color: return "Farbe"
        case .image: return "Bild"
        case .files: return item.filePaths.count == 1 ? "Datei" : "\(item.filePaths.count) Dateien"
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

/// Bild mit einmaligem Scan-Strich, darunter der erkannte Text.
private struct ImageDetail: View {
    let image: NSImage?
    let recognizedText: String

    @State private var scan: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay {
                        if !recognizedText.isEmpty {
                            GeometryReader { geometry in
                                LinearGradient(colors: [.clear, Color.accentColor.opacity(0.45), .clear],
                                               startPoint: .top, endPoint: .bottom)
                                    .frame(height: 50)
                                    .offset(y: scan * (geometry.size.height + 50) - 50)
                                    .opacity(scan < 1 ? 1 : 0)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .allowsHitTesting(false)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .onAppear {
                        scan = 0
                        withAnimation(.easeInOut(duration: 0.9).delay(0.15)) { scan = 1 }
                    }
            }
            if !recognizedText.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Erkannter Text", systemImage: "text.viewfinder")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Scrolling {
                        Text(recognizedText)
                            .font(.system(size: 12))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 64)
                }
            }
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
                        value("Deckkraft", "\(Int((color.alpha * 100).rounded())) %")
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
            ForEach(paths.prefix(6), id: \.self) { path in
                HStack(spacing: 10) {
                    if let icon = ImageCache.fileIcon(path: path) {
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
