import AppKit
import SwiftUI

/// Große Vorschau mit der Leertaste, wie Übersicht im Finder: ← → blättern, Leertaste oder Esc schließt.
struct QuickPreview: View {
    let record: ScreenshotRecord
    let library: ScreenshotLibrary

    @State private var image: NSImage?
    @Environment(\.isSnapshot) private var isSnapshot

    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial)
                .overlay(Color.black.opacity(0.25))
                .contentShape(Rectangle())
                .onTapGesture { library.previewPath = nil }
            VStack(spacing: 14) {
                Group {
                    if let shown = image ?? ThumbnailLoader.cached(record.url, 520)
                        ?? (isSnapshot ? ThumbnailLoader.render(record.url, 1200).map(ThumbnailLoader.wrap) : nil) {
                        Image(nsImage: shown)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                    } else {
                        ProgressView()
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white.opacity(0.15), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.35), radius: 30, y: 14)
                .id(record.path)
                .transition(.opacity)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onTapGesture(count: 2) { library.open(record) }

                HStack(spacing: 10) {
                    if let category = record.category {
                        Image(systemName: category.symbol)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(Color(nsColor: category.tint)))
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(record.isAnalyzed ? record.displayTitle : record.url.deletingPathExtension().lastPathComponent)
                            .font(.system(size: 14, weight: .semibold))
                            .lineLimit(1)
                        Text(record.date.formatted(date: .long, time: .shortened))
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 20)
                    Text("← →  Blättern     Leertaste  Schließen")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Capsule().fill(.regularMaterial))
                .frame(maxWidth: 640)
            }
            .padding(36)
        }
        .animation(.smooth(duration: 0.2), value: record.path)
        .task(id: record.path) {
            image = nil
            image = await ThumbnailLoader.load(record.url, 2400)
        }
    }
}
