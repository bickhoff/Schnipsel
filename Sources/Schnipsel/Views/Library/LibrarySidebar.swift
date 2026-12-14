import AppKit
import SwiftUI

struct LibrarySidebar: View {
    let library: ScreenshotLibrary
    @Binding var filter: LibraryFilter

    var body: some View {
        let counts = Self.counts(library.records)
        VStack(spacing: 0) {
            List(selection: Binding(get: { filter }, set: { filter = $0 ?? .all })) {
                Section("Bibliothek") {
                    ForEach([LibraryFilter.all, .today, .week], id: \.self) { item in
                        row(item, counts[item] ?? 0)
                    }
                }
                Section("Themen") {
                    ForEach(ScreenshotCategory.allCases) { category in
                        let count = counts[.category(category)] ?? 0
                        if count > 0 { row(.category(category), count) }
                    }
                }
            }
            .listStyle(.sidebar)
            .animation(.smooth(duration: 0.3), value: counts)
            AnalysisStatus(library: library)
        }
    }

    /// Alle Zahlen in einem Durchgang statt einmal je Eintrag der Seitenleiste.
    static func counts(_ records: [ScreenshotRecord]) -> [LibraryFilter: Int] {
        let calendar = Calendar.current
        let weekAgo = Date().addingTimeInterval(-7 * 86_400)
        var counts: [LibraryFilter: Int] = [.all: records.count]
        for record in records {
            if record.date > weekAgo {
                counts[.week, default: 0] += 1
                if calendar.isDateInToday(record.date) { counts[.today, default: 0] += 1 }
            }
            if let category = record.category { counts[.category(category), default: 0] += 1 }
        }
        return counts
    }

    private func row(_ item: LibraryFilter, _ count: Int) -> some View {
        HStack {
            Label {
                Text(item.title)
            } icon: {
                Image(systemName: item.symbol).foregroundStyle(item.tint)
            }
            Spacer()
            Text("\(count)")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(count)))
        }
        .tag(item)
    }
}

/// Fortschritt der Analyse, mit Pause.
struct AnalysisStatus: View {
    let library: ScreenshotLibrary

    var body: some View {
        let total = library.records.count
        let done = library.analyzedCount
        VStack(alignment: .leading, spacing: 8) {
            if total > 0 && done < total {
                HStack(spacing: 8) {
                    Image(systemName: Intelligence.isAvailable ? "sparkles" : "text.viewfinder")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Intelligence.isAvailable ? AnyShapeStyle(IntelligenceGlow.gradient) : AnyShapeStyle(Color.accentColor))
                        .symbolEffect(.pulse, isActive: !library.isPaused)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(library.isPaused ? "Analyse pausiert" : "Wird sortiert …")
                            .font(.system(size: 11.5, weight: .semibold))
                        Text("\(done) von \(total)")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .contentTransition(.numericText(value: Double(done)))
                    }
                    Spacer()
                    Button { library.isPaused.toggle() } label: {
                        Image(systemName: library.isPaused ? "play.fill" : "pause.fill")
                            .font(.system(size: 10, weight: .bold))
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(Color.primary.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                    .help(library.isPaused ? "Weiter sortieren" : "Pausieren")
                }
                GeometryReader { geometry in
                    Capsule().fill(Color.primary.opacity(0.08))
                        .overlay(alignment: .leading) {
                            Capsule()
                                .fill(Intelligence.isAvailable ? AnyShapeStyle(IntelligenceGlow.gradient) : AnyShapeStyle(Color.accentColor))
                                .frame(width: max(6, geometry.size.width * Double(done) / Double(max(total, 1))))
                                .animation(.smooth(duration: 0.6), value: done)
                        }
                }
                .frame(height: 5)
            } else if total > 0 {
                Label(String(localized: "Alle \(total) sortiert"), systemImage: "checkmark.circle.fill")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
    }
}
