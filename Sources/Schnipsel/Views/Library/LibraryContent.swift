import AppKit
import SchnipselCore
import SwiftUI

struct LibraryContent: View {
    let library: ScreenshotLibrary
    let records: [ScreenshotRecord]
    @Binding var filter: LibraryFilter
    let query: String
    @Binding var selection: String?

    /// Kacheln schweben nur beim Öffnen und nach einem Themenwechsel ein, nicht beim Scrollen.
    @State private var entranceStart = Date()

    @Environment(\.isSnapshot) private var isSnapshot

    var body: some View {
        let shown = filtered
        let animatesEntrance = Date().timeIntervalSince(entranceStart) < 0.9
        let sections = sections(shown)
        SnapshotSafeScroll {
            // Ein einziges träges Raster mit Abschnitten: Gebaut werden nur die Kacheln im Blick,
            // nicht alle tausend Bildschirmfotos.
            TileGrid {
                Section {
                } header: {
                    VStack(alignment: .leading, spacing: 26) {
                        header(count: shown.count)
                        if filter == .all && query.isEmpty && records.contains(where: \.isAnalyzed) {
                            ThemeGallery(records: records) { filter = .category($0) }
                        }
                        if records.isEmpty {
                            emptyState
                        } else if shown.isEmpty {
                            ContentUnavailableView.search(text: query).padding(.top, 40)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                ForEach(sections, id: \.title) { section in
                    Section {
                        if isSnapshot {
                            // Standbild: eine feste Reihe statt des trägen Rasters.
                            HStack(alignment: .top, spacing: 18) {
                                ForEach(Array(section.records.prefix(3).enumerated()), id: \.element.path) { index, record in
                                    ScreenshotTile(record: record, index: index, isSelected: selection == record.path, isAnalyzing: false,
                                         animatesEntrance: false, library: library) {}
                                        .frame(width: 260)
                                }
                            }
                        } else {
                        ForEach(Array(section.records.enumerated()), id: \.element.path) { index, record in
                            ScreenshotTile(record: record, index: index, isSelected: selection == record.path,
                                 isAnalyzing: library.analyzingPath == record.path,
                                 animatesEntrance: animatesEntrance, library: library) {
                                selection = selection == record.path ? nil : record.path
                                // Leertaste soll die Vorschau öffnen, nicht ins Suchfeld tippen.
                                NSApp.keyWindow?.makeFirstResponder(nil)
                            }
                        }
                        }
                    } header: {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(section.title).font(.system(size: 17, weight: .bold))
                            Text("\(section.records.count)")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 14)
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 16)
            .padding(.bottom, 30)
            .animation(.smooth(duration: 0.4), value: filter)
        }
        .background(LibraryBackdrop(tint: filter.tint))
        .onChange(of: filter) { entranceStart = Date() }
        .onChange(of: library.selection, initial: true) { library.previewOrder = filtered.map(\.path) }
    }

    private var filtered: [ScreenshotRecord] {
        let search = SearchQuery(query)
        return records.filter { filter.includes($0) && (search.isEmpty || search.matches(key: $0.searchKey)) }
    }

    private func header(count: Int) -> some View {
        HStack(alignment: .center, spacing: 14) {
            Image(systemName: filter.symbol)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 46, height: 46)
                .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(filter.tint.gradient))
                .shadow(color: filter.tint.opacity(0.4), radius: 10, y: 4)
                .contentTransition(.symbolEffect(.replace))
            VStack(alignment: .leading, spacing: 2) {
                Text(filter.title)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .contentTransition(.opacity)
                Text(count == 1 ? String(localized: "1 Bildschirmfoto") : String(localized: "\(count.formatted()) Bildschirmfotos"))
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText(value: Double(count)))
            }
            Spacer()
        }
        .id(filter)
        .transition(.opacity.combined(with: .offset(y: 6)))
    }

    /// Nach Zeit gruppiert: Heute, Gestern, Diese Woche, dann Monate.
    private static let monthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("LLLL yyyy")
        return formatter
    }()

    private func sections(_ records: [ScreenshotRecord]) -> [(title: String, records: [ScreenshotRecord])] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let yesterday = today.addingTimeInterval(-86_400)
        let weekAgo = Date().addingTimeInterval(-7 * 86_400)
        // Die Liste ist nach Datum sortiert: Der Monatsname wird nur bei jedem Monatswechsel formatiert.
        var monthTitle = ""
        var monthStart = Date.distantFuture
        var result: [(title: String, records: [ScreenshotRecord])] = []
        for record in records {
            let title: String
            if record.date >= today { title = String(localized: "Heute") }
            else if record.date >= yesterday { title = String(localized: "Gestern") }
            else if record.date > weekAgo { title = String(localized: "Diese Woche") }
            else {
                if record.date < monthStart || monthTitle.isEmpty {
                    monthStart = calendar.dateInterval(of: .month, for: record.date)?.start ?? record.date
                    monthTitle = Self.monthFormatter.string(from: record.date)
                }
                title = monthTitle
            }
            if result.last?.title == title { result[result.count - 1].records.append(record) } else { result.append((title, [record])) }
        }
        return result
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "camera.viewfinder")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(.secondary)
            Text(library.isScanning ? "Bildschirmfotos werden gesucht …" : "Keine Bildschirmfotos gefunden")
                .font(.system(size: 15, weight: .semibold))
            Text("Schnipsel zeigt hier alles aus deinem Screenshot-Ordner „\(ScreenshotWatcher.folder.lastPathComponent)“.")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 100)
    }
}

/// Weicher Farbschimmer in der Farbe des gewählten Themas.
struct LibraryBackdrop: View {
    let tint: Color

    var body: some View {
        // Verläufe statt großer Unschärfe: gleich weich, aber ohne Rechenlast beim Scrollen.
        ZStack {
            Color(nsColor: .windowBackgroundColor)
            RadialGradient(colors: [tint.opacity(0.13), tint.opacity(0)], center: UnitPoint(x: 0.05, y: 0), startRadius: 0, endRadius: 520)
            RadialGradient(colors: [Color.accentColor.opacity(0.05), Color.accentColor.opacity(0)], center: UnitPoint(x: 0.9, y: 0.95),
                           startRadius: 0, endRadius: 480)
        }
        .animation(.smooth(duration: 0.6), value: tint)
        .ignoresSafeArea()
    }
}

/// Waagrechtes Scrollen, in Standbildern ohne ScrollView.
struct SnapshotSafeHorizontalScroll<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.isSnapshot) private var isSnapshot

    var body: some View {
        if isSnapshot { content } else { ScrollView(.horizontal) { content }.scrollIndicators(.never) }
    }
}

/// Raster der Kacheln: in der App träge geladen, in Standbildern vollständig (dort mit festen drei Spalten).
struct TileGrid<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.isSnapshot) private var isSnapshot

    var body: some View {
        let columns = isSnapshot
            ? Array(repeating: GridItem(.flexible(), spacing: 18), count: 3)
            : [GridItem(.adaptive(minimum: 210, maximum: 300), spacing: 18)]
        if isSnapshot {
            // Standbilder rendern kein träges Raster.
            VStack(alignment: .leading, spacing: 18) { content }
        } else {
            LazyVGrid(columns: columns, alignment: .leading, spacing: 22) { content }
        }
    }
}
