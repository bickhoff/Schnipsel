import AppKit
import SwiftUI

/// Eine Kachel im Raster: Vorschaubild, Themen-Abzeichen, Titel und Schnellaktionen beim Überfahren.
struct ScreenshotTile: View {
    let record: ScreenshotRecord
    let index: Int
    let isSelected: Bool
    let isAnalyzing: Bool
    let library: ScreenshotLibrary
    let select: () -> Void
    @State private var isHovered = false
    @State private var appeared: Bool
    @Environment(\.isSnapshot) private var isSnapshot

    init(record: ScreenshotRecord, index: Int, isSelected: Bool, isAnalyzing: Bool, animatesEntrance: Bool,
         library: ScreenshotLibrary, select: @escaping () -> Void) {
        self.record = record
        self.index = index
        self.isSelected = isSelected
        self.isAnalyzing = isAnalyzing
        self.library = library
        self.select = select
        _appeared = State(initialValue: !animatesEntrance)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        VStack(alignment: .leading, spacing: 10) {
            // Fester Rahmen 16:10; das Bild füllt ihn und wird zugeschnitten.
            Color.primary.opacity(0.04)
                .aspectRatio(16 / 10, contentMode: .fit)
                .overlay { Thumbnail(url: record.url, maxPixel: 520) }
                .overlay { if isAnalyzing { ScanBeam() } }
                .clipShape(shape)
                .overlay(shape.strokeBorder(isSelected ? Color.accentColor : Color.primary.opacity(0.1),
                                            lineWidth: isSelected ? 3 : 0.5))
                .overlay(alignment: .topLeading) {
                    if let category = record.category {
                        HStack(spacing: 4) {
                            Image(systemName: category.symbol).font(.system(size: 9, weight: .bold))
                            if isHovered { Text(category.title).font(.system(size: 10, weight: .semibold)).lineLimit(1) }
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .frame(height: 22)
                        .background(Capsule().fill(Color(nsColor: category.tint)))
                        .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 0.5))
                        .padding(8)
                        .transition(.scale.combined(with: .opacity))
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if isHovered {
                        HStack(spacing: 4) {
                            quick("doc.on.doc", String(localized: "Bild kopieren")) { library.copyImage(record) }
                            quick("folder", String(localized: "Im Finder zeigen")) { library.reveal(record) }
                        }
                        .padding(8)
                        .transition(.scale(scale: 0.8).combined(with: .opacity))
                    }
                }
                // Schatten nur unter der Kachel unter dem Zeiger: Hunderte weiche Schatten bremsen das Scrollen.
                .shadow(color: .black.opacity(isHovered ? 0.2 : 0), radius: isHovered ? 16 : 0, y: isHovered ? 8 : 0)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    if record.usedIntelligence == true {
                        Image(systemName: "sparkles")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(IntelligenceGlow.gradient)
                    }
                    Text(record.isAnalyzed ? record.displayTitle : "Wird sortiert …")
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                        .foregroundStyle(record.isAnalyzed ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
                }
                Text(record.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 2)
        }
        .scaleEffect(isHovered ? 1.025 : (isSelected ? 0.985 : 1))
        .offset(y: isHovered ? -3 : 0)
        .opacity(appeared || isSnapshot ? 1 : 0)
        .offset(y: appeared || isSnapshot ? 0 : 14)
        .animation(.spring(duration: 0.35, bounce: 0.2), value: isHovered)
        .animation(.spring(duration: 0.3, bounce: 0.3), value: isSelected)
        .animation(.smooth(duration: 0.4), value: record.isAnalyzed)
        .contentShape(Rectangle())
        // Rollt das Raster unter dem ruhenden Zeiger durch, ist das kein Hover.
        .onHover { hovering in isHovered = hovering && !library.isScrolling }
        .onTapGesture(count: 2) { library.open(record) }
        .onTapGesture(perform: select)
        .contextMenu {
            Button("Öffnen") { library.open(record) }
            Button("Bild kopieren") { library.copyImage(record) }
            Button("Text kopieren") { library.copyText(record) }.disabled(record.text?.isEmpty ?? true)
            Button("Im Finder zeigen") { library.reveal(record) }
            Divider()
            Button("In den Papierkorb", role: .destructive) { library.moveToTrash(record) }
        }
        .onAppear {
            guard !appeared else { return }
            withAnimation(.smooth(duration: 0.45).delay(Double(min(index, 12)) * 0.035)) { appeared = true }
        }
    }

    private func quick(_ symbol: String, _ help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 28, height: 28)
                .background(Circle().fill(.ultraThickMaterial))
                .shadow(color: .black.opacity(0.15), radius: 3, y: 1)
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

/// Scan-Strahl über der Kachel, die gerade sortiert wird.
struct ScanBeam: View {
    var body: some View {
        TimelineView(.animation) { context in
            let phase = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.4) / 1.4
            GeometryReader { geometry in
                ZStack(alignment: .top) {
                    Color.accentColor.opacity(0.12)
                    LinearGradient(colors: [Color.accentColor.opacity(0), Color.accentColor.opacity(0.45)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: 40)
                        .offset(y: phase * (geometry.size.height + 40) - 40)
                    Rectangle().fill(.white).frame(height: 2)
                        .shadow(color: .accentColor, radius: 6)
                        .offset(y: phase * (geometry.size.height + 40) - 1)
                }
            }
        }
        .allowsHitTesting(false)
    }
}
