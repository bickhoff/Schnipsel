import AppKit
import SchnipselCore
import SwiftUI

/// Der Screenshot-Manager: alle Bildschirmfotos, sortiert nach Thema und Zeit, durchsuchbar nach Inhalt.
struct LibraryView: View {
    let library: ScreenshotLibrary

    enum Filter: Hashable {
        case all, today, week, category(ScreenshotCategory)
    }

    @State private var filter: Filter = .all
    @State private var query = ""
    @State private var selection: String?

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 220, ideal: 240)
        } detail: {
            HStack(spacing: 0) {
                grid
                if let record = selectedRecord {
                    Divider()
                    Inspector(record: record, library: library, close: { selection = nil })
                        .frame(width: 340)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .animation(.smooth(duration: 0.3), value: selection)
        }
        .searchable(text: $query, placement: .toolbar, prompt: "Text, Objekte oder Titel")
        .frame(minWidth: 900, minHeight: 560)
        .onAppear { library.refresh() }
    }

    private var selectedRecord: ScreenshotRecord? {
        selection.flatMap { path in library.records.first { $0.path == path } }
    }

    // MARK: Seitenleiste

    private var sidebar: some View {
        let records = library.records
        let calendar = Calendar.current
        return VStack(spacing: 0) {
            List(selection: Binding(get: { filter }, set: { filter = $0 ?? .all })) {
                Section("Bibliothek") {
                    row("Alle Bildschirmfotos", "photo.on.rectangle", records.count, .all)
                    row("Heute", "sun.max", records.filter { calendar.isDateInToday($0.date) }.count, .today)
                    row("Letzte 7 Tage", "calendar",
                        records.filter { $0.date > Date().addingTimeInterval(-7 * 86_400) }.count, .week)
                }
                Section("Themen") {
                    ForEach(ScreenshotCategory.allCases) { category in
                        let count = records.filter { $0.category == category }.count
                        if count > 0 {
                            row(category.title, category.symbol, count, .category(category), tint: Color(nsColor: category.tint))
                        }
                    }
                }
            }
            .listStyle(.sidebar)
            progress
        }
    }

    private func row(_ title: String, _ symbol: String, _ count: Int, _ tag: Filter, tint: Color = .accentColor) -> some View {
        HStack {
            Label {
                Text(title)
            } icon: {
                Image(systemName: symbol).foregroundStyle(tint)
            }
            Spacer()
            Text("\(count)")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(count)))
        }
        .tag(tag)
    }

    /// Fortschritt der Analyse, mit Pause.
    private var progress: some View {
        let total = library.records.count
        let done = library.analyzedCount
        return VStack(alignment: .leading, spacing: 6) {
            if total > 0 && done < total {
                HStack(spacing: 6) {
                    Image(systemName: Intelligence.isAvailable ? "sparkles" : "text.viewfinder")
                        .foregroundStyle(Intelligence.isAvailable ? AnyShapeStyle(IntelligenceGlow.gradient) : AnyShapeStyle(Color.accentColor))
                        .symbolEffect(.pulse, isActive: !library.isPaused)
                    Text(library.isPaused ? "Analyse pausiert" : "Analysiere \(done) von \(total)")
                        .font(.system(size: 11, weight: .medium))
                        .monospacedDigit()
                    Spacer()
                    Button {
                        library.isPaused.toggle()
                    } label: {
                        Image(systemName: library.isPaused ? "play.fill" : "pause.fill")
                    }
                    .buttonStyle(.plain)
                    .help(library.isPaused ? "Weiter analysieren" : "Analyse pausieren")
                }
                ProgressView(value: Double(done), total: Double(max(total, 1)))
                    .progressViewStyle(.linear)
                    .tint(.accentColor)
            } else if total > 0 {
                Label("Alle \(total) analysiert", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            Text(Intelligence.isAvailable ? "Mit Apple Intelligence, Texterkennung und Objekterkennung – alles lokal."
                                          : "Mit Texterkennung und Objekterkennung – alles lokal.")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
        }
        .padding(12)
    }

    // MARK: Raster

    private var filtered: [ScreenshotRecord] {
        let calendar = Calendar.current
        let search = SearchQuery(query)
        return library.records.filter { record in
            let matchesFilter: Bool = switch filter {
            case .all: true
            case .today: calendar.isDateInToday(record.date)
            case .week: record.date > Date().addingTimeInterval(-7 * 86_400)
            case .category(let category): record.category == category
            }
            return matchesFilter && (search.isEmpty || search.matches(key: record.searchKey))
        }
    }

    /// Nach Zeit gruppiert: Heute, Gestern, Diese Woche, dann Monate.
    private var sections: [(title: String, records: [ScreenshotRecord])] {
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "LLLL yyyy"
        var result: [(String, [ScreenshotRecord])] = []
        for record in filtered {
            let title: String
            if calendar.isDateInToday(record.date) {
                title = "Heute"
            } else if calendar.isDateInYesterday(record.date) {
                title = "Gestern"
            } else if record.date > Date().addingTimeInterval(-7 * 86_400) {
                title = "Diese Woche"
            } else {
                title = formatter.string(from: record.date)
            }
            if result.last?.0 == title { result[result.count - 1].1.append(record) } else { result.append((title, [record])) }
        }
        return result
    }

    private var grid: some View {
        ScrollView {
            if library.records.isEmpty {
                emptyState
            } else if filtered.isEmpty {
                ContentUnavailableView.search(text: query)
                    .padding(.top, 80)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 200, maximum: 280), spacing: 16)], spacing: 18,
                          pinnedViews: [.sectionHeaders]) {
                    ForEach(sections, id: \.title) { section in
                        Section {
                            ForEach(section.records) { record in
                                Tile(record: record, isSelected: selection == record.path,
                                     isAnalyzing: library.analyzingPath == record.path)
                                    .onTapGesture { selection = selection == record.path ? nil : record.path }
                                    .simultaneousGesture(TapGesture(count: 2).onEnded { library.open(record) })
                                    .contextMenu { contextMenu(record) }
                            }
                        } header: {
                            HStack {
                                Text(section.title).font(.system(size: 15, weight: .bold))
                                Text("\(section.records.count)").font(.system(size: 12)).foregroundStyle(.secondary)
                                Spacer()
                            }
                            .padding(.vertical, 6)
                            .background(.bar)
                        }
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle(navigationTitle)
    }

    private var navigationTitle: String {
        switch filter {
        case .all: "Bildschirmfotos"
        case .today: "Heute"
        case .week: "Letzte 7 Tage"
        case .category(let category): category.title
        }
    }

    @ViewBuilder
    private func contextMenu(_ record: ScreenshotRecord) -> some View {
        Button("Öffnen") { library.open(record) }
        Button("Bild kopieren") { library.copyImage(record) }
        Button("Text kopieren") { library.copyText(record) }.disabled(record.text?.isEmpty ?? true)
        Button("Im Finder zeigen") { library.reveal(record) }
        Divider()
        Button("In den Papierkorb", role: .destructive) { library.moveToTrash(record) }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "camera.viewfinder")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(.secondary)
            Text(library.isScanning ? "Bildschirmfotos werden gesucht …" : "Keine Bildschirmfotos gefunden")
                .font(.system(size: 15, weight: .semibold))
            Text("Schnipsel zeigt hier alles aus deinem Screenshot-Ordner: \(ScreenshotWatcher.folder.lastPathComponent).")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 120)
    }
}

// MARK: - Kachel

private struct Tile: View {
    let record: ScreenshotRecord
    let isSelected: Bool
    let isAnalyzing: Bool

    @State private var isHovered = false
    @State private var appeared = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        VStack(alignment: .leading, spacing: 8) {
            Thumbnail(url: record.url, maxPixel: 520)
                .aspectRatio(16 / 10, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .background(Color.primary.opacity(0.05))
                .clipShape(shape)
                .overlay {
                    if isAnalyzing { ScanBeam().clipShape(shape) }
                }
                .overlay(shape.strokeBorder(isSelected ? Color.accentColor : Color.primary.opacity(0.08),
                                            lineWidth: isSelected ? 3 : 0.5))
                .overlay(alignment: .topLeading) {
                    if let category = record.category {
                        Image(systemName: category.symbol)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(Color(nsColor: category.tint)))
                            .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
                            .padding(7)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .shadow(color: .black.opacity(isHovered ? 0.18 : 0.06), radius: isHovered ? 12 : 4, y: isHovered ? 6 : 2)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    if record.usedIntelligence == true {
                        Image(systemName: "sparkles")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(IntelligenceGlow.gradient)
                    }
                    Text(record.isAnalyzed ? record.displayTitle : "Wird analysiert …")
                        .font(.system(size: 12.5, weight: .semibold))
                        .lineLimit(1)
                        .foregroundStyle(record.isAnalyzed ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
                        .contentTransition(.opacity)
                }
                Text(record.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
        .scaleEffect(isHovered ? 1.02 : 1)
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 8)
        .animation(.smooth(duration: 0.25), value: isHovered)
        .animation(.smooth(duration: 0.4), value: record.isAnalyzed)
        .onHover { isHovered = $0 }
        .onAppear { withAnimation(.smooth(duration: 0.35)) { appeared = true } }
        .contentShape(Rectangle())
    }
}

/// Lädt Vorschaubilder im Hintergrund, damit das Raster flüssig scrollt.
private struct Thumbnail: View {
    let url: URL
    let maxPixel: Int

    private static let cache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 400
        return cache
    }()

    @State private var image: NSImage?

    var body: some View {
        ZStack {
            if let image {
                Image(nsImage: image).resizable().scaledToFill().transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .task(id: url) {
            let key = "\(maxPixel):\(url.path)" as NSString
            if let cached = Self.cache.object(forKey: key) {
                image = cached
                return
            }
            let size = maxPixel
            let loaded = await Task.detached(priority: .userInitiated) { () -> NSImage? in
                let options: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: size,
                ]
                guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                      let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
                return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
            }.value
            if let loaded {
                Self.cache.setObject(loaded, forKey: key)
                withAnimation(.smooth(duration: 0.25)) { image = loaded }
            }
        }
    }
}

/// Scan-Strahl über der Kachel, die gerade analysiert wird.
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
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Spacer()
                    Button(action: close) {
                        Image(systemName: "xmark.circle.fill").font(.system(size: 16)).foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                Thumbnail(url: record.url, maxPixel: 1200)
                    .aspectRatio(CGFloat(max(record.width, 1)) / CGFloat(max(record.height, 1)), contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: .black.opacity(0.15), radius: 10, y: 4)
                    .onTapGesture(count: 2) { library.open(record) }

                VStack(alignment: .leading, spacing: 6) {
                    Text(record.displayTitle)
                        .font(.system(size: 18, weight: .bold))
                        .textSelection(.enabled)
                    if let category = record.category {
                        Label(category.title, systemImage: category.symbol)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color(nsColor: category.tint))
                    }
                    Text("\(record.date.formatted(date: .long, time: .shortened)) · \(record.width) × \(record.height)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                    if record.usedIntelligence == true {
                        Label("Eingeordnet mit Apple Intelligence", systemImage: "sparkles")
                            .font(.system(size: 11))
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
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Erkannte Inhalte").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                        FlowChips(labels: labels)
                    }
                }

                if let text = record.text, !text.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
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
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.05)))
                    }
                } else if !record.isAnalyzed {
                    Label("Wird gerade analysiert …", systemImage: "text.viewfinder")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(18)
        }
        .background(.background)
    }

    private func action(_ title: String, _ symbol: String, role: ButtonRole? = nil, perform: @escaping () -> Void) -> some View {
        Button(role: role, action: perform) {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 14, weight: .medium))
                Text(title).font(.system(size: 10.5, weight: .medium))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.06)))
            .foregroundStyle(role == .destructive ? AnyShapeStyle(Color.red) : AnyShapeStyle(.primary))
        }
        .buttonStyle(.plain)
    }
}

private struct FlowChips: View {
    let labels: [String]

    var body: some View {
        // Einfaches Umbrechen über ein Raster mit fester Spaltenbreite.
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 80), spacing: 6, alignment: .leading)], alignment: .leading, spacing: 6) {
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
