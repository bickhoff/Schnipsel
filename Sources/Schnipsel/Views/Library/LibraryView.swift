import AppKit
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
                    ScreenshotInspector(record: record, library: library, close: { library.selection = nil })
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
        case .all: String(localized: "Alle Bildschirmfotos")
        case .today: String(localized: "Heute")
        case .week: String(localized: "Letzte 7 Tage")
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
