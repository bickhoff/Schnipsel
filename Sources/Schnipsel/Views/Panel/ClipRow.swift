import SchnipselCore
import SwiftUI

/// Eine Zeile. Ihr Hintergrund ist die gemeinsame Linse, die Zeile selbst bleibt ruhig.
/// Gleichheit ohne die Handler: Beim Scrollen wird eine Zeile nur verschoben, nicht neu gezeichnet.
struct ClipRow: View, @preconcurrency Equatable {
    static func == (lhs: ClipRow, rhs: ClipRow) -> Bool {
        lhs.index == rhs.index && lhs.isSelected == rhs.isSelected && lhs.isHovered == rhs.isHovered
            && lhs.isPasting == rhs.isPasting && lhs.isRecognizing == rhs.isRecognizing
            && lhs.markOrder == rhs.markOrder && lhs.isUnlocked == rhs.isUnlocked
            && lhs.showsSeparator == rhs.showsSeparator && lhs.thumbnailURL == rhs.thumbnailURL
            && lhs.query == rhs.query && lhs.item == rhs.item
    }

    let item: ClipItem
    let index: Int
    let query: SearchQuery
    let thumbnailURL: URL?
    let isSelected: Bool
    let isHovered: Bool
    let isPasting: Bool
    var isRecognizing = false
    /// Position im Einfüge-Stapel, falls markiert.
    var markOrder: Int?
    var isUnlocked = false
    let showsSeparator: Bool
    let onPaste: () -> Void
    let onDelete: () -> Void
    let onPin: () -> Void
    let dragProvider: () -> NSItemProvider

    private var isMonospaced: Bool { item.kind == .code || item.kind == .color || item.oneTimeCode != nil }
    /// Gesperrt und noch nicht per Touch ID freigegeben (Passwörter bleiben immer verdeckt).
    private var isHidden: Bool { item.isSecret || (item.isLocked && !isUnlocked) }

    var body: some View {
        HStack(spacing: 12) {
            KeyCap(number: index < 9 ? index + 1 : nil, isSelected: isSelected, isPasting: isPasting)
            Glyph(item: item, thumbnailURL: thumbnailURL, isLifted: isSelected, isPasting: isPasting,
                  isScanning: isRecognizing, isHidden: isHidden)
                .overlay(alignment: .topLeading) {
                    if let markOrder {
                        Text("\(markOrder)")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(width: 17, height: 17)
                            .background(Circle().fill(Color.accentColor))
                            .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                            .offset(x: -6, y: -6)
                            .transition(.scale.combined(with: .opacity))
                    }
                }

            VStack(alignment: .leading, spacing: 2) {
                title
                    .lineLimit(1)
                    .truncationMode(item.kind == .files || item.kind == .link ? .middle : .tail)
                MetaLine(item: item, isPasting: isPasting, isRecognizing: isRecognizing, isHidden: isHidden)
            }

            Spacer(minLength: 8)

            ZStack(alignment: .trailing) {
                if isHovered && !isPasting {
                    HStack(spacing: 4) {
                        RowButton(symbol: item.isPinned ? "pin.slash" : "pin",
                                  help: item.isPinned ? String(localized: "Lösen (⌘P)") : String(localized: "Anheften (⌘P)"),
                                  tint: .accentColor, action: onPin)
                        RowButton(symbol: "xmark", help: String(localized: "Aus dem Verlauf entfernen (⌫)"), tint: .red, action: onDelete)
                    }
                    .transition(.blurReplace)
                } else if isSelected && !isPasting {
                    Image(systemName: "return")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.tertiary)
                        .padding(.trailing, 4)
                        .transition(.blurReplace)
                }
            }
            .frame(width: 52, alignment: .trailing)
        }
        .padding(.leading, 12)
        .padding(.trailing, 10)
        .frame(height: Metrics.rowHeight)
        .background {
            if markOrder != nil {
                RoundedRectangle(cornerRadius: Metrics.rowRadius, style: .continuous)
                    .fill(Color.accentColor.opacity(0.09))
                    .transition(.opacity)
            }
        }
        .animation(.smooth(duration: 0.2), value: markOrder)
        .overlay(alignment: .bottom) {
            // Trennlinie unter dem letzten angehefteten Eintrag.
            if showsSeparator {
                Rectangle()
                    .fill(Color.primary.opacity(0.1))
                    .frame(height: 0.5)
                    .padding(.horizontal, 14)
                    .offset(y: Metrics.rowSpacing / 2 + 0.5)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onPaste)
        .onDrag(dragProvider)
        .animation(.smooth(duration: 0.2), value: isSelected)
        .animation(.snappy(duration: 0.18), value: isHovered)
        .animation(.easeOut(duration: 0.12), value: isPasting)
        .help(item.kind == .image ? "" : String(item.text.prefix(600)))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, onPaste)
    }

    private func font(weight: Font.Weight) -> Font {
        isMonospaced ? .system(size: 12.5, weight: weight, design: .monospaced) : .system(size: 13.5, weight: weight)
    }

    /// Beim Suchen ein Ausschnitt um den Treffer, die Treffer selbst in der Akzentfarbe.
    @ViewBuilder
    private var title: some View {
        let base = isPasting ? AnyShapeStyle(Color.white) : AnyShapeStyle(.primary)
        if isHidden {
            HStack(spacing: 6) {
                Image(systemName: item.isSecret ? "key.fill" : "lock.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                Text(item.isSecret ? "Passwort  ••••••••" : "Gesperrter Eintrag")
                    .font(font(weight: .medium))
                    .foregroundStyle(base)
            }
        } else if let code = item.oneTimeCode {
            // Einmalcode groß und in Dreiergruppen.
            Text(code.count == 6 ? code.prefix(3) + " " + code.suffix(3) : code)
                .font(.system(size: 17, weight: .bold, design: .monospaced))
                .tracking(1.5)
                .foregroundStyle(base)
        } else if let excerpt = searchExcerpt {
            Text(highlighted(excerpt)).font(font(weight: .medium)).foregroundStyle(base)
        } else {
            Text(plainTitle).font(font(weight: .medium)).foregroundStyle(base)
        }
    }

    private func highlighted(_ excerpt: (text: String, highlights: [Range<String.Index>])) -> AttributedString {
        var attributed = AttributedString(excerpt.text)
        for range in excerpt.highlights {
            guard let converted = Range(range, in: attributed) else { continue }
            attributed[converted].foregroundColor = isPasting ? .white : .accentColor
            attributed[converted].font = font(weight: .bold)
        }
        return attributed
    }

    private var searchExcerpt: (text: String, highlights: [Range<String.Index>])? {
        guard !query.isEmpty else { return nil }
        let source = switch item.kind {
        case .image: item.ocrText ?? ""
        case .files: item.filePaths.map { ($0 as NSString).lastPathComponent }.joined(separator: ", ")
        default: item.text
        }
        guard let excerpt = query.excerpt(of: source), !excerpt.highlights.isEmpty else { return nil }
        return excerpt
    }

    private var plainTitle: String {
        switch item.kind {
        case .link:
            // Ohne `https://` und `www.` – der Rest ist das, was man wiedererkennt.
            var text = item.preview
            for prefix in ["https://", "http://", "www."] where text.hasPrefix(prefix) {
                text.removeFirst(prefix.count)
            }
            if text.hasSuffix("/") { text.removeLast() }
            return text
        case .image:
            guard let text = item.recognizedText else { return String(localized: "Bild") }
            return String(localized: "„\(String(text.split(whereSeparator: \.isWhitespace).joined(separator: " ").prefix(80)))“")
        default:
            return item.preview
        }
    }
}

private struct KeyCap: View {
    let number: Int?
    let isSelected: Bool
    let isPasting: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 6.5, style: .continuous)
        ZStack {
            if isPasting {
                Image(systemName: "checkmark")
                    .font(.system(size: 10.5, weight: .bold))
                    .transition(.blurReplace)
            } else if let number {
                Text("\(number)")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .transition(.blurReplace)
            }
        }
        .foregroundStyle(isPasting ? AnyShapeStyle(Color.white)
                         : isSelected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.secondary))
        .frame(width: 22, height: 22)
        .background(shape.fill(isPasting ? Color.white.opacity(0.2)
                               : isSelected ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.05)))
        .overlay(shape.strokeBorder(isPasting ? Color.white.opacity(0.3) : Color.primary.opacity(isSelected ? 0 : 0.08),
                                    lineWidth: 0.5))
        .opacity(number == nil && !isPasting ? 0 : 1)
    }
}

/// Farbe kommt nur aus dem Inhalt: Bild, Farbwert, Datei-Icon und die App, aus der kopiert wurde.
struct Glyph: View {
    let item: ClipItem
    let thumbnailURL: URL?
    let isLifted: Bool
    let isPasting: Bool
    var isScanning = false
    var isHidden = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        Group {
            if let expiresAt = item.expiresAt, item.oneTimeCode != nil {
                CountdownRing(expiresAt: expiresAt, isPasting: isPasting)
                    .frame(width: 36, height: 36)
            } else if isHidden {
                symbol(item.isSecret ? "key.fill" : "lock.fill")
                    .frame(width: 36, height: 36)
                    .clipShape(shape)
                    .overlay(shape.strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
            } else if item.kind == .files, let path = item.filePaths.first, let icon = ImageCache.fileIcon(path: path) {
                // Datei-Icons haben eigenen Rand, daher etwas größer, aber im selben Raster.
                Image(nsImage: icon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 40, height: 40)
                    .frame(width: 36, height: 36)
            } else {
                tile
                    .frame(width: 36, height: 36)
                    .overlay { if isScanning { ScanShimmer() } }
                    .clipShape(shape)
                    .overlay(shape.strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
            }
        }
        .overlay(alignment: .bottomTrailing) { badge }
        .scaleEffect(isLifted ? 1.06 : 1)
        .offset(y: isLifted ? -0.5 : 0)
        .shadow(color: .black.opacity(isLifted ? 0.14 : 0), radius: 5, y: 2)
    }

    @ViewBuilder
    private var tile: some View {
        switch item.kind {
        case .image:
            if let thumbnailURL, let image = ImageCache.thumbnail(at: thumbnailURL) {
                Image(nsImage: image).resizable().scaledToFill()
            } else {
                symbol("photo")
            }
        case .color:
            if let color = Classifier.hexColor(item.text.trimmingCharacters(in: .whitespacesAndNewlines)) {
                Color(red: color.red, green: color.green, blue: color.blue, opacity: color.alpha)
            } else {
                symbol("paintpalette")
            }
        case .link:
            symbol("link")
        case .code:
            symbol("curlybraces")
        case .files:
            symbol("doc")
        case .text:
            symbol("text.alignleft")
        }
    }

    private func symbol(_ name: String) -> some View {
        ZStack {
            Rectangle().fill(isPasting ? Color.white.opacity(0.18) : Color.primary.opacity(0.06))
            Image(systemName: name)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(isPasting ? AnyShapeStyle(Color.white) : AnyShapeStyle(.secondary))
        }
    }

    @ViewBuilder
    private var badge: some View {
        if item.isRemote {
            // Per Handoff von iPhone, iPad oder einem anderen Mac.
            Image(systemName: "iphone.gen3")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 17, height: 17)
                .background(Circle().fill(Color.accentColor))
                .overlay(Circle().strokeBorder(.white, lineWidth: 1))
                .offset(x: 5, y: 5)
        } else if item.kind != .files, let bundleID = item.sourceBundleID, let icon = ImageCache.appIcon(bundleID: bundleID) {
            Image(nsImage: icon)
                .resizable()
                .frame(width: 17, height: 17)
                .shadow(color: .black.opacity(0.22), radius: 1.5, y: 0.5)
                .offset(x: 5, y: 5)
        }
    }
}

/// Ein Lichtstreifen fährt immer wieder über das Vorschaubild, solange Text erkannt wird.
private struct ScanShimmer: View {
    var body: some View {
        TimelineView(.animation) { context in
            let phase = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.1) / 1.1
            GeometryReader { geometry in
                ZStack(alignment: .top) {
                    Color.accentColor.opacity(0.18)
                    LinearGradient(colors: [Color.accentColor.opacity(0), Color.accentColor.opacity(0.55)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: 14)
                        .offset(y: phase * (geometry.size.height + 14) - 14)
                    Rectangle()
                        .fill(Color.white)
                        .frame(height: 1.5)
                        .shadow(color: .accentColor, radius: 3)
                        .offset(y: phase * (geometry.size.height + 14) - 1)
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// Ring, der bis zum Verfallen des Einmalcodes abläuft.
private struct CountdownRing: View {
    let expiresAt: Date
    let isPasting: Bool
    static let lifetime: TimeInterval = 120

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let remaining = max(0, expiresAt.timeIntervalSince(context.date))
            ZStack {
                Circle().stroke(Color.primary.opacity(0.1), lineWidth: 3)
                Circle()
                    .trim(from: 0, to: remaining / Self.lifetime)
                    .stroke(remaining < 20 ? Color.orange : Color.accentColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1), value: remaining)
                Text("\(Int(remaining.rounded(.up)))")
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(isPasting ? AnyShapeStyle(Color.white) : AnyShapeStyle(.secondary))
                    .contentTransition(.numericText(countsDown: true))
            }
            .padding(3)
        }
    }
}

struct MetaLine: View {
    let item: ClipItem
    var isPasting = false
    var isRecognizing = false
    var isHidden = false

    private static let relative: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter
    }()

    var body: some View {
        HStack(spacing: 4) {
            if isRecognizing {
                Image(systemName: "text.viewfinder")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .symbolEffect(.pulse)
            }
            if item.isPinned {
                Image(systemName: "pin.fill")
                    .font(.system(size: 8.5, weight: .semibold))
                    .rotationEffect(.degrees(40))
                    .foregroundStyle(isPasting ? Color.white : Color.accentColor)
            }
            Text(description)
                .font(.system(size: 11))
                .lineLimit(1)
        }
        .foregroundStyle(isPasting ? AnyShapeStyle(Color.white.opacity(0.78)) : AnyShapeStyle(.secondary))
    }

    private var description: String {
        let age = Date().timeIntervalSince(item.date)
        let when = age < 45 ? String(localized: "gerade eben") : Self.relative.localizedString(for: item.date, relativeTo: Date())
        var details: [String] = switch item.kind {
        case .image: ["\(item.pixelWidth) × \(item.pixelHeight)"]
        case .files: [item.filePaths.count == 1 ? String(localized: "1 Datei") : String(localized: "\(item.filePaths.count) Dateien")]
        case .link: [String(localized: "Link")]
        case .color: [String(localized: "Farbe")]
        default: [item.characterCount == 1 ? String(localized: "1 Zeichen") : String(localized: "\(item.characterCount.formatted()) Zeichen")]
        }
        if isRecognizing {
            details.append(String(localized: "Text wird erkannt …"))
        } else if item.recognizedText != nil {
            details.append(String(localized: "Text erkannt"))
        }
        if isHidden {
            details = [item.isSecret ? String(localized: "Im Schlüsselbund") : String(localized: "Mit Touch ID geschützt")]
        } else if item.oneTimeCode != nil {
            details = [String(localized: "Einmalcode")]
        } else if let result = item.mathResult {
            details.append("= " + MathExpression.format(result))
        }
        let source = (item.isRemote ? (item.sourceApp ?? SourceName.otherDevice) : item.sourceApp).map(SourceName.localized)
        return ([source, when].compactMap { $0 } + details).joined(separator: " · ")
    }
}

private struct RowButton: View {
    let symbol: String
    let help: String
    let tint: Color
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(isHovered ? AnyShapeStyle(Color.white) : AnyShapeStyle(.secondary))
                .frame(width: 22, height: 22)
                .background(Circle().fill(isHovered ? tint : Color.primary.opacity(0.07)))
                .scaleEffect(isHovered ? 1.08 : 1)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { value in
            withAnimation(.snappy(duration: 0.16)) { isHovered = value }
        }
        .help(help)
    }
}
