import Charts
import SchnipselCore
import SwiftUI

/// Der Rückblick: was, wann und wo du kopierst und einfügst.
struct DashboardView: View {
    let usage: UsageStore
    @Environment(\.isSnapshot) private var isSnapshotMode

    init(usage: UsageStore, showsFinalState: Bool = false) {
        self.usage = usage
        _appeared = State(initialValue: showsFinalState)
    }

    enum Span: String, CaseIterable, Identifiable {
        case week = "7 Tage", month = "30 Tage", all = "Gesamt"
        var id: String { rawValue }
        var title: String {
            switch self {
            case .week: String(localized: "7 Tage")
            case .month: String(localized: "30 Tage")
            case .all: String(localized: "Gesamt")
            }
        }
        var days: Int? { switch self { case .week: 7; case .month: 30; case .all: nil } }
    }

    @State private var span: Span = .week
    @State private var appeared = false

    var body: some View {
        let insights = usage.insights(days: span.days)
        SnapshotSafeScroll {
            VStack(alignment: .leading, spacing: 18) {
                header(insights)
                if insights.copies + insights.pastes == 0 {
                    emptyState
                } else {
                    HStack(spacing: 14) {
                        StatCard(title: String(localized: "Kopiert"), value: Double(insights.copies), symbol: "doc.on.doc",
                                 tint: .accentColor, appeared: appeared, delay: 0)
                        StatCard(title: String(localized: "Eingefügt"), value: Double(insights.pastes), symbol: "arrow.down.doc",
                                 tint: .teal, appeared: appeared, delay: 0.06)
                        StatCard(title: String(localized: "Gesparte Tippzeit"), value: insights.savedMinutes, symbol: "keyboard",
                                 tint: .orange, appeared: appeared, delay: 0.12, unit: String(localized: "Min."))
                        StatCard(title: String(localized: "Tage in Folge"), value: Double(insights.streak), symbol: "flame",
                                 tint: .pink, appeared: appeared, delay: 0.18)
                    }
                    ActivityCard(days: insights.days, appeared: appeared)
                        .modifier(Entrance(appeared: appeared, delay: 0.22))
                    HStack(alignment: .top, spacing: 14) {
                        AppsCard(title: String(localized: "Woher du kopierst"), symbol: "arrow.up.forward.app", apps: insights.sources,
                                 tint: .accentColor, appeared: appeared)
                            .modifier(Entrance(appeared: appeared, delay: 0.3))
                        KindsCard(kinds: insights.kinds, appeared: appeared)
                            .modifier(Entrance(appeared: appeared, delay: 0.36))
                    }
                    HStack(alignment: .top, spacing: 14) {
                        HoursCard(hours: insights.hours, busiest: insights.busiestHour, appeared: appeared)
                            .modifier(Entrance(appeared: appeared, delay: 0.42))
                        if let favorite = insights.favorite {
                            FavoriteCard(preview: favorite.preview, count: favorite.count)
                                .modifier(Entrance(appeared: appeared, delay: 0.48))
                        } else {
                            AppsCard(title: String(localized: "Wohin du einfügst"), symbol: "arrow.down.forward.app", apps: insights.targets,
                                     tint: .teal, appeared: appeared)
                                .modifier(Entrance(appeared: appeared, delay: 0.48))
                        }
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 38)
            .padding(.bottom, 28)
        }
        .frame(minWidth: 760, minHeight: 600)
        .background(Backdrop())
        .onAppear { if !appeared { replay() } }
        .onChange(of: span) { replay() }
    }

    private func replay() {
        appeared = false
        DispatchQueue.main.async {
            withAnimation(.smooth(duration: 0.9)) { appeared = true }
        }
    }

    private func header(_ insights: Insights) -> some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Dein Rückblick")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                Text(summary(insights))
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .contentTransition(.opacity)
            }
            Spacer()
            if isSnapshotMode {
                // Standbilder zeichnen keinen echten Umschalter; diese Nachbildung zeigt denselben Zustand.
                HStack(spacing: 2) {
                    ForEach(Span.allCases) { item in
                        Text(item.title)
                            .font(.system(size: 12, weight: item == span ? .semibold : .regular))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(item == span ? Color.white : Color.clear)
                                .shadow(color: .black.opacity(item == span ? 0.12 : 0), radius: 1.5, y: 0.5))
                    }
                }
                .padding(2)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.primary.opacity(0.07)))
                .frame(width: 260)
            } else {
                Picker("Zeitraum", selection: $span) {
                    ForEach(Span.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 260)
            }
        }
    }

    private func summary(_ insights: Insights) -> String {
        var parts: [String] = []
        if span.days != nil, insights.previousCopies > 0 {
            let change = Double(insights.copies - insights.previousCopies) / Double(insights.previousCopies) * 100
            let percent = (abs(change) / 100).formatted(.percent.precision(.fractionLength(0)))
            parts.append(change >= 0 ? String(localized: "\(percent) mehr kopiert als im Zeitraum davor")
                                     : String(localized: "\(percent) weniger kopiert als im Zeitraum davor"))
        }
        if let app = insights.sources.first { parts.append(String(localized: "am meisten aus \(SourceName.localized(app.name))")) }
        if let hour = insights.busiestHour { parts.append(String(localized: "am aktivsten gegen \(hour) Uhr")) }
        return parts.isEmpty ? String(localized: "Alles bleibt auf diesem Mac.") : parts.joined(separator: " · ")
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "chart.bar.xaxis")
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(.secondary)
            Text("Noch keine Daten in diesem Zeitraum")
                .font(.system(size: 15, weight: .semibold))
            Text("Kopiere und füge ein – dein Rückblick füllt sich von selbst.")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 80)
        .modifier(DashCard())
    }
}

// MARK: - Bausteine

/// Glasfläche ab macOS 26, sonst Milchglas.
struct DashCard: ViewModifier {
    @Environment(\.isSnapshot) private var isSnapshot
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        Group {
            if isSnapshot {
                content.background(shape.fill(colorScheme == .dark ? Color(white: 0.18, opacity: 0.8) : Color(white: 1, opacity: 0.7)))
            } else if #available(macOS 26.0, *) {
                content.glassEffect(.regular, in: shape)
            } else {
                content.background(shape.fill(.regularMaterial))
            }
        }
        .overlay(shape.strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5))
    }
}

/// Karten gleiten nacheinander herein.
struct Entrance: ViewModifier {
    let appeared: Bool
    let delay: Double

    func body(content: Content) -> some View {
        content
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 16)
            .scaleEffect(appeared ? 1 : 0.98)
            .animation(.smooth(duration: 0.6).delay(delay), value: appeared)
    }
}

/// Zahl, die beim Erscheinen von 0 hochzählt.
struct CountUp: View, @preconcurrency Animatable {
    var value: Double
    var decimals = 0

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(value.formatted(.number.precision(.fractionLength(decimals))))
            .monospacedDigit()
    }
}

private struct StatCard: View {
    let title: String
    let value: Double
    let symbol: String
    let tint: Color
    let appeared: Bool
    let delay: Double
    var unit: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(Circle().fill(tint.opacity(0.15)))
                .symbolEffect(.bounce, value: appeared)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                CountUp(value: appeared ? value : 0, decimals: unit != nil && value < 10 ? 1 : 0)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .animation(.smooth(duration: 1.4).delay(delay + 0.1), value: appeared)
                if let unit {
                    Text(unit).font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary)
                }
            }
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .modifier(DashCard())
        .modifier(Entrance(appeared: appeared, delay: delay))
    }
}

private struct CardTitle: View {
    let title: String
    let symbol: String

    var body: some View {
        Label(title, systemImage: symbol)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.secondary)
    }
}

private struct ActivityCard: View {
    let days: [Insights.Day]
    let appeared: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardTitle(title: String(localized: "Aktivität"), symbol: "chart.bar")
            Chart(days) { day in
                BarMark(x: .value("Tag", day.date, unit: .day), y: .value("Anzahl", appeared ? day.copies : 0))
                    .foregroundStyle(by: .value("Art", String(localized: "Kopiert")))
                    .cornerRadius(4)
                BarMark(x: .value("Tag", day.date, unit: .day), y: .value("Anzahl", appeared ? day.pastes : 0))
                    .foregroundStyle(by: .value("Art", String(localized: "Eingefügt")))
                    .cornerRadius(4)
            }
            .chartForegroundStyleScale([String(localized: "Kopiert"): Color.accentColor, String(localized: "Eingefügt"): Color.teal])
            .chartYScale(domain: 0...max(1, days.map { $0.copies + $0.pastes }.max() ?? 1))
            .chartLegend(position: .top, alignment: .trailing)
            .animation(.spring(duration: 0.9, bounce: 0.15).delay(0.25), value: appeared)
            .frame(height: 190)
        }
        .padding(18)
        .modifier(DashCard())
    }
}

private struct AppsCard: View {
    let title: String
    let symbol: String
    let apps: [Insights.AppCount]
    let tint: Color
    let appeared: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardTitle(title: title, symbol: symbol)
            if apps.isEmpty {
                Text("Noch keine Daten").font(.system(size: 12)).foregroundStyle(.tertiary)
            }
            let peak = Double(apps.first?.count ?? 1)
            ForEach(Array(apps.enumerated()), id: \.element.id) { index, app in
                HStack(spacing: 10) {
                    Group {
                        if let bundleID = app.bundleID, let icon = ImageCache.appIcon(bundleID: bundleID) {
                            Image(nsImage: icon).resizable()
                        } else {
                            Image(systemName: "app.dashed").resizable().foregroundStyle(.secondary)
                        }
                    }
                    .frame(width: 22, height: 22)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(SourceName.localized(app.name)).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                            Spacer()
                            Text("\(app.count)").font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(.secondary).monospacedDigit()
                        }
                        GeometryReader { geometry in
                            Capsule().fill(tint.opacity(0.15))
                                .overlay(alignment: .leading) {
                                    Capsule().fill(tint)
                                        .frame(width: geometry.size.width * (appeared ? Double(app.count) / peak : 0))
                                        .animation(.spring(duration: 0.9, bounce: 0.2).delay(0.35 + Double(index) * 0.07), value: appeared)
                                }
                        }
                        .frame(height: 6)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .modifier(DashCard())
    }
}

private struct KindsCard: View {
    let kinds: [ClipKind: Int]
    let appeared: Bool

    static func label(_ kind: ClipKind) -> String {
        switch kind {
        case .text: String(localized: "Text")
        case .link: String(localized: "Links")
        case .code: String(localized: "Code")
        case .color: String(localized: "Farben")
        case .image: String(localized: "Bilder")
        case .files: String(localized: "Dateien")
        }
    }

    var body: some View {
        let sorted = kinds.sorted { $0.value > $1.value }
        let total = max(1, kinds.values.reduce(0, +))
        VStack(alignment: .leading, spacing: 12) {
            CardTitle(title: String(localized: "Was du kopierst"), symbol: "square.stack.3d.up")
            HStack(spacing: 18) {
                Chart(sorted, id: \.key) { entry in
                    SectorMark(angle: .value("Anzahl", appeared ? entry.value : 0), innerRadius: .ratio(0.62), angularInset: 2)
                        .foregroundStyle(by: .value("Art", Self.label(entry.key)))
                        .cornerRadius(4)
                }
                .chartLegend(.hidden)
                .animation(.spring(duration: 1.1, bounce: 0.1).delay(0.4), value: appeared)
                .frame(width: 140, height: 140)
                .overlay {
                    VStack(spacing: 0) {
                        CountUp(value: appeared ? Double(total) : 0)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .animation(.smooth(duration: 1.2).delay(0.4), value: appeared)
                        Text("Einträge").font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(sorted.prefix(6), id: \.key) { entry in
                        HStack(spacing: 6) {
                            Text(Self.label(entry.key)).font(.system(size: 12, weight: .medium))
                            Spacer()
                            Text((Double(entry.value) / Double(total)).formatted(.percent.precision(.fractionLength(0))))
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .modifier(DashCard())
    }
}

private struct HoursCard: View {
    let hours: [Int]
    let busiest: Int?
    let appeared: Bool

    var body: some View {
        let peak = Double(max(1, hours.max() ?? 1))
        VStack(alignment: .leading, spacing: 12) {
            CardTitle(title: String(localized: "Wann du aktiv bist"), symbol: "clock")
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(0..<24, id: \.self) { hour in
                    let intensity = Double(hours[hour]) / peak
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(Color.accentColor.opacity(0.12 + 0.88 * intensity))
                        .frame(height: 14 + 46 * intensity)
                        .scaleEffect(y: appeared ? 1 : 0.05, anchor: .bottom)
                        .animation(.spring(duration: 0.7, bounce: 0.25).delay(0.45 + Double(hour) * 0.02), value: appeared)
                        .help(String(localized: "\(hour)–\(hour + 1) Uhr: \(hours[hour])"))
                }
            }
            .frame(height: 60, alignment: .bottom)
            HStack {
                ForEach(["0", "6", "12", "18", "24"], id: \.self) { label in
                    Text(label).font(.system(size: 10)).foregroundStyle(.tertiary)
                    if label != "24" { Spacer() }
                }
            }
            if let busiest {
                Text("Am meisten los zwischen \(busiest) und \(busiest + 1) Uhr.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .modifier(DashCard())
    }
}

private struct FavoriteCard: View {
    let preview: String
    let count: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardTitle(title: String(localized: "Dein Lieblingsschnipsel"), symbol: "heart")
            Text("„\(preview)“")
                .font(.system(size: 16, weight: .semibold, design: .serif))
                .lineLimit(4)
            Text("\(count)-mal eingefügt")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.pink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .modifier(DashCard())
    }
}

/// Weiche Farbflecken hinter dem Glas.
private struct Backdrop: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
            Circle().fill(Color.accentColor.opacity(colorScheme == .dark ? 0.25 : 0.18)).frame(width: 520).blur(radius: 120)
                .offset(x: -260, y: -220)
            Circle().fill(Color.teal.opacity(colorScheme == .dark ? 0.2 : 0.15)).frame(width: 460).blur(radius: 120)
                .offset(x: 300, y: 260)
            Circle().fill(Color.orange.opacity(colorScheme == .dark ? 0.14 : 0.1)).frame(width: 380).blur(radius: 110)
                .offset(x: 320, y: -240)
        }
        .ignoresSafeArea()
    }
}

/// Standbilder können nicht scrollen – dort einfach ohne ScrollView.
struct SnapshotSafeScroll<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.isSnapshot) private var isSnapshot

    var body: some View {
        if isSnapshot { content } else { ScrollView { content } }
    }
}
