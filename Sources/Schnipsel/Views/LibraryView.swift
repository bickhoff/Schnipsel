import AppKit
import CryptoKit
import SchnipselCore
import SwiftUI

/// Der Screenshot-Manager: alle Bildschirmfotos, sortiert nach Thema und Zeit, durchsuchbar nach Inhalt.
struct LibraryView: View {
    let library: ScreenshotLibrary

    @State private var filter: LibraryFilter = .all
    @State private var query = ""

    var body: some View {
        NavigationSplitView {
            LibrarySidebar(library: library, filter: $filter)
                .navigationSplitViewColumnWidth(min: 220, ideal: 240)
        } detail: {
            let selection = Binding(get: { library.selection }, set: { library.selection = $0 })
            HStack(spacing: 0) {
                LibraryContent(library: library, records: library.records, filter: $filter, query: query,
                               selection: selection)
                if let record = library.selection.flatMap({ path in library.records.first { $0.path == path } }) {
                    Inspector(record: record, library: library, close: { library.selection = nil })
                        .frame(width: 340)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .animation(.smooth(duration: 0.35), value: library.selection)
            .overlay {
                if let path = library.previewPath, let record = library.records.first(where: { $0.path == path }) {
                    QuickPreview(record: record, library: library)
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }
            }
            .animation(.smooth(duration: 0.25), value: library.previewPath)
            .navigationTitle("")
        }
        .searchable(text: $query, placement: .toolbar, prompt: "Text, Objekte oder Titel")
        .frame(minWidth: 940, minHeight: 600)
        .onAppear { library.refresh() }
    }
}

enum LibraryFilter: Hashable {
    case all, today, week, category(ScreenshotCategory)

    var title: String {
        switch self {
        case .all: "Alle Bildschirmfotos"
        case .today: "Heute"
        case .week: "Letzte 7 Tage"
        case .category(let category): category.title
        }
    }

    var symbol: String {
        switch self {
        case .all: "photo.on.rectangle.angled"
        case .today: "sun.max"
        case .week: "calendar"
        case .category(let category): category.symbol
        }
    }

    var tint: Color {
        if case .category(let category) = self { return Color(nsColor: category.tint) }
        return .accentColor
    }

    func includes(_ record: ScreenshotRecord) -> Bool {
        switch self {
        case .all: true
        case .today: Calendar.current.isDateInToday(record.date)
        case .week: record.date > Date().addingTimeInterval(-7 * 86_400)
        case .category(let category): record.category == category
        }
    }
}

// MARK: - Seitenleiste

private struct LibrarySidebar: View {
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
private struct AnalysisStatus: View {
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
                Label("Alle \(total) sortiert", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
    }
}

// MARK: - Inhalt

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
                                    Tile(record: record, index: index, isSelected: selection == record.path, isAnalyzing: false,
                                         animatesEntrance: false, library: library) {}
                                        .frame(width: 260)
                                }
                            }
                        } else {
                        ForEach(Array(section.records.enumerated()), id: \.element.path) { index, record in
                            Tile(record: record, index: index, isSelected: selection == record.path,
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
        .background(Backdrop(tint: filter.tint))
        .onChange(of: filter) { entranceStart = Date() }
        .onChange(of: library.previewPath) { library.previewOrder = filtered.map(\.path) }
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
                Text(count == 1 ? "1 Bildschirmfoto" : "\(count.formatted()) Bildschirmfotos")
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
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "LLLL yyyy"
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
            if record.date >= today { title = "Heute" }
            else if record.date >= yesterday { title = "Gestern" }
            else if record.date > weekAgo { title = "Diese Woche" }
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
private struct Backdrop: View {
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

// MARK: - Themen-Galerie

/// Große Karten je Thema mit dem neuesten Bildschirmfoto als Titelbild.
private struct ThemeGallery: View {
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

private struct ThemeCard: View {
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
                    Text(count == 1 ? "1 Foto" : "\(count) Fotos")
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

// MARK: - Kachel

private struct Tile: View {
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
                            quick("doc.on.doc", "Bild kopieren") { library.copyImage(record) }
                            quick("folder", "Im Finder zeigen") { library.reveal(record) }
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

/// Lädt Vorschaubilder im Hintergrund, damit das Raster flüssig scrollt. Füllt den Rahmen und wird zugeschnitten.
struct Thumbnail: View {
    let url: URL
    let maxPixel: Int

    @State private var image: NSImage?
    @Environment(\.isSnapshot) private var isSnapshot

    var body: some View {
        GeometryReader { geometry in
            if let shown = image ?? (isSnapshot ? ThumbnailLoader.render(url, maxPixel).map(ThumbnailLoader.wrap) : nil) {
                Image(nsImage: shown)
                    .resizable()
                    .scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height, alignment: .top)
                    .clipped()
                    .transition(.opacity)
            }
        }
        .task(id: url) {
            if let cached = ThumbnailLoader.cached(url, maxPixel) { image = cached; return }
            // Kurz warten: Bei schnellem Scrollen ist die Kachel oft schon wieder weg.
            try? await Task.sleep(for: .milliseconds(60))
            guard !Task.isCancelled, let loaded = await ThumbnailLoader.load(url, maxPixel), !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) { image = loaded }
        }
    }
}

/// Vorschaubilder: im Speicher, auf der Platte (Caches) und höchstens vier gleichzeitig erzeugt.
/// Bildschirmfotos sind große PNGs; einmal verkleinert lädt die JPEG-Kopie in wenigen Millisekunden.
enum ThumbnailLoader {
    private static let memory: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.totalCostLimit = 160 * 1024 * 1024
        return cache
    }()

    private static let queue: OperationQueue = {
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 4
        queue.qualityOfService = .userInitiated
        return queue
    }()

    private static let folder: URL = {
        let folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("app.schnipsel.mac/Vorschaubilder", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }()

    private static func key(_ url: URL, _ maxPixel: Int) -> NSString { "\(maxPixel):\(url.path)" as NSString }

    @MainActor
    static func cached(_ url: URL, _ maxPixel: Int) -> NSImage? { memory.object(forKey: key(url, maxPixel)) }

    static func load(_ url: URL, _ maxPixel: Int) async -> NSImage? {
        let image: CGImage? = await withCheckedContinuation { continuation in
            queue.addOperation { continuation.resume(returning: diskCached(url, maxPixel) ?? render(url, maxPixel)) }
        }
        guard let image else { return nil }
        let wrapped = wrap(image)
        memory.setObject(wrapped, forKey: key(url, maxPixel), cost: image.width * image.height * 4)
        return wrapped
    }

    static func wrap(_ image: CGImage) -> NSImage { NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height)) }

    /// Aus dem Original verkleinert und gleich dekodiert, damit das Zeichnen den Hauptthread nicht aufhält.
    static func render(_ url: URL, _ maxPixel: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        if maxPixel <= 800 { store(image, at: diskURL(url, maxPixel)) }
        return image
    }

    private static func diskURL(_ url: URL, _ maxPixel: Int) -> URL? {
        guard let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate else { return nil }
        let name = "\(url.path)|\(modified.timeIntervalSince1970)|\(maxPixel)"
        let digest = SHA256.hash(data: Data(name.utf8)).prefix(12).map { String(format: "%02x", $0) }.joined()
        return folder.appendingPathComponent(digest + ".jpg")
    }

    private static func diskCached(_ url: URL, _ maxPixel: Int) -> CGImage? {
        guard maxPixel <= 800, let file = diskURL(url, maxPixel),
              let source = CGImageSourceCreateWithURL(file as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    }

    private static func store(_ image: CGImage, at url: URL?) {
        guard let url, let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.jpeg" as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.82] as CFDictionary)
        CGImageDestinationFinalize(destination)
    }
}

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

/// Scan-Strahl über der Kachel, die gerade sortiert wird.
private struct ScanBeam: View {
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

// MARK: - Detailspalte

private struct Inspector: View {
    let record: ScreenshotRecord
    let library: ScreenshotLibrary
    let close: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    if let category = record.category {
                        Label(category.title, systemImage: category.symbol)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .frame(height: 24)
                            .background(Capsule().fill(Color(nsColor: category.tint)))
                    }
                    Spacer()
                    Button(action: close) {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(Color.primary.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                }
                Color.primary.opacity(0.04)
                    .aspectRatio(CGFloat(max(record.width, 1)) / CGFloat(max(record.height, 1)), contentMode: .fit)
                    .overlay { Thumbnail(url: record.url, maxPixel: 1400) }
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
                    .onTapGesture(count: 2) { library.open(record) }
                    .id(record.path)
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))

                VStack(alignment: .leading, spacing: 6) {
                    Text(record.displayTitle)
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .textSelection(.enabled)
                    Text("\(record.date.formatted(date: .long, time: .shortened)) · \(record.width) × \(record.height)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                    if record.usedIntelligence == true {
                        Label("Eingeordnet mit Apple Intelligence", systemImage: "sparkles")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(IntelligenceGlow.gradient)
                    }
                }

                HStack(spacing: 8) {
                    action("Kopieren", "doc.on.doc") { library.copyImage(record) }
                    action("Finder", "folder") { library.reveal(record) }
                    action("Öffnen", "arrow.up.forward.square") { library.open(record) }
                    action("Löschen", "trash", role: .destructive) {
                        library.moveToTrash(record)
                        close()
                    }
                }

                if let labels = record.labels, !labels.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Erkannte Inhalte").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 6, alignment: .leading)],
                                  alignment: .leading, spacing: 6) {
                            ForEach(labels, id: \.self) { label in
                                Text(label)
                                    .font(.system(size: 11, weight: .medium))
                                    .lineLimit(1)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(Color.accentColor.opacity(0.12)))
                                    .foregroundStyle(Color.accentColor)
                            }
                        }
                    }
                }

                if let text = record.text, !text.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Erkannter Text").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                            Spacer()
                            Button("Kopieren") { library.copyText(record) }
                                .buttonStyle(.link)
                                .font(.system(size: 11.5))
                        }
                        Text(text)
                            .font(.system(size: 12))
                            .lineSpacing(2)
                            .lineLimit(40)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.05)))
                    }
                } else if !record.isAnalyzed {
                    Label("Wird gerade sortiert …", systemImage: "text.viewfinder")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(20)
            .animation(.smooth(duration: 0.3), value: record)
        }
        .background(.regularMaterial)
    }

    private func action(_ title: String, _ symbol: String, role: ButtonRole? = nil, perform: @escaping () -> Void) -> some View {
        Button(role: role, action: perform) {
            VStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 14, weight: .medium))
                Text(title).font(.system(size: 10.5, weight: .medium))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.primary.opacity(0.06)))
            .foregroundStyle(role == .destructive ? AnyShapeStyle(Color.red) : AnyShapeStyle(.primary))
        }
        .buttonStyle(.plain)
    }
}

/// Waagrechtes Scrollen, in Standbildern ohne ScrollView.
private struct SnapshotSafeHorizontalScroll<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.isSnapshot) private var isSnapshot

    var body: some View {
        if isSnapshot { content } else { ScrollView(.horizontal) { content }.scrollIndicators(.never) }
    }
}

/// Raster der Kacheln: in der App träge geladen, in Standbildern vollständig (dort mit festen drei Spalten).
private struct TileGrid<Content: View>: View {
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
