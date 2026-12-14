import AppKit
import SwiftUI

/// Große Karten je Thema mit dem neuesten Bildschirmfoto als Titelbild.
struct ThemeGallery: View {
    let records: [ScreenshotRecord]
    let select: (ScreenshotCategory) -> Void

    @State private var appeared = false
    @Environment(\.isSnapshot) private var isSnapshot

    var body: some View {
        let themes = Self.themes(records)

        VStack(alignment: .leading, spacing: 12) {
            Text("Themen").font(.system(size: 17, weight: .bold))
            SnapshotSafeHorizontalScroll {
                HStack(spacing: 14) {
                    ForEach(Array(themes.prefix(isSnapshot ? 4 : 99).enumerated()), id: \.element.0) { index, theme in
                        ThemeCard(category: theme.0, cover: theme.1.cover, count: theme.1.count) { select(theme.0) }
                            .opacity(appeared || isSnapshot ? 1 : 0)
                            .offset(x: appeared || isSnapshot ? 0 : 24)
                            .animation(.smooth(duration: 0.5).delay(Double(index) * 0.05), value: appeared)
                    }
                }
                .padding(.vertical, 6)
            }
        }
        .onAppear { appeared = true }
    }

    /// Ein Durchgang: Anzahl je Thema und das neueste Foto als Titelbild.
    static func themes(_ records: [ScreenshotRecord]) -> [(ScreenshotCategory, (cover: ScreenshotRecord, count: Int))] {
        var grouped: [ScreenshotCategory: (cover: ScreenshotRecord, count: Int)] = [:]
        for record in records {
            guard let category = record.category else { continue }
            if let entry = grouped[category] { grouped[category] = (entry.cover, entry.count + 1) } else { grouped[category] = (record, 1) }
        }
        return grouped.map { ($0.key, $0.value) }.sorted { ($0.1.count, $0.0.title) > ($1.1.count, $1.0.title) }
    }
}

struct ThemeCard: View {
    let category: ScreenshotCategory
    let cover: ScreenshotRecord?
    let count: Int
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        let tint = Color(nsColor: category.tint)
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        Button(action: action) {
            ZStack(alignment: .bottomLeading) {
                Color.clear
                    .overlay {
                        if let cover { Thumbnail(url: cover.url, maxPixel: 480).blur(radius: 3) }
                    }
                    .clipped()
                    .scaleEffect(isHovered ? 1.08 : 1.02)
                // Verlauf in Themenfarbe: das Titelbild schimmert nur durch, die Schrift bleibt ruhig lesbar.
                LinearGradient(colors: [tint.opacity(0.55), tint.opacity(0.95)], startPoint: .top, endPoint: .bottom)
                LinearGradient(colors: [.white.opacity(0.18), .clear], startPoint: .topLeading, endPoint: .center)
                VStack(alignment: .leading, spacing: 4) {
                    Image(systemName: category.symbol)
                        .font(.system(size: 15, weight: .bold))
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(.white.opacity(0.25)))
                    Spacer()
                    Text(category.title)
                        .font(.system(size: 14, weight: .bold))
                        .lineLimit(1)
                    Text(count == 1 ? String(localized: "1 Foto") : String(localized: "\(count) Fotos"))
                        .font(.system(size: 11.5, weight: .medium))
                        .opacity(0.85)
                }
                .foregroundStyle(.white)
                .padding(14)
            }
            .frame(width: 190, height: 130)
            .clipShape(shape)
            .overlay(shape.strokeBorder(.white.opacity(0.25), lineWidth: 0.5))
            .shadow(color: tint.opacity(isHovered ? 0.45 : 0.2), radius: isHovered ? 16 : 8, y: isHovered ? 8 : 4)
            .scaleEffect(isHovered ? 1.03 : 1)
        }
        .buttonStyle(.plain)
        .onHover { hovering in withAnimation(.smooth(duration: 0.25)) { isHovered = hovering } }
    }
}
