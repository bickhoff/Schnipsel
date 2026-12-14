import SwiftUI

struct Header: View {
    let query: String
    let matches: Int
    let total: Int
    let isPaused: Bool
    let actions: PanelActions

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(query.isEmpty ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.secondary))
            if query.isEmpty {
                Text("Tippen zum Suchen")
                    .font(.system(size: 14))
                    .foregroundStyle(.tertiary)
            } else {
                HStack(spacing: 1) {
                    Text(query)
                        .font(.system(size: 14, weight: .medium))
                        .lineLimit(1)
                        .truncationMode(.head)
                    Caret()
                }
            }

            Spacer(minLength: 8)

            if total > 0 {
                Text(query.isEmpty ? "\(total)" : "\(matches) von \(total)")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText(value: Double(query.isEmpty ? total : matches)))
                    .padding(.horizontal, 7)
                    .frame(minWidth: 20, minHeight: 18)
                    .background(Capsule().fill(Color.primary.opacity(0.06)))
                    .animation(.smooth(duration: 0.2), value: matches)
            }

            if isPaused {
                Label("Pausiert", systemImage: "pause.fill")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 7)
                    .frame(minHeight: 18)
                    .background(Capsule().fill(Color.orange.opacity(0.14)))
            }

            if total > 0 {
                ClearButton(action: actions.clear)
                    .transition(.blurReplace)
            }
            IconButton(symbol: "camera", help: String(localized: "Mit dem iPhone fotografieren oder Dokument scannen"),
                       nudge: .wiggle, action: actions.importFromCamera)
            IconButton(symbol: "gearshape", help: String(localized: "Einstellungen (⌘,)"), nudge: .rotate, action: actions.openSettings)
        }
        .padding(.leading, 20)
        .padding(.trailing, 12)
        .frame(height: Metrics.headerHeight)
    }
}

/// Blinkt zweimal pro Sekunde – und nur, solange gesucht wird.
private struct Caret: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.55)) { context in
            let isOn = Int(context.date.timeIntervalSinceReferenceDate / 0.55) % 2 == 0
            RoundedRectangle(cornerRadius: 1)
                .fill(Color.accentColor)
                .frame(width: 2, height: 17)
                .opacity(isOn ? 1 : 0.15)
        }
    }
}

struct Footer: View {
    enum Mode: Equatable {
        case list
        case preview(hasText: Bool)
        case palette
        case intelligence(done: Bool)
        case qr
        case marked(Int)
    }

    let mode: Mode
    let count: Int
    let canPaste: Bool

    var body: some View {
        HStack(spacing: 16) {
            switch mode {
            case .list:
                if count > 0 {
                    Hint(keys: count > 1 ? "1–\(min(count, 9))" : "1", label: canPaste ? String(localized: "Einfügen") : String(localized: "Kopieren"))
                    Hint(keys: "␣", label: String(localized: "Vorschau"))
                    Hint(keys: "⌘K", label: String(localized: "Aktionen"))
                }
                Spacer()
                Hint(keys: "esc", label: String(localized: "Schließen"))
            case .preview(let hasText):
                Hint(keys: "↩", label: canPaste ? String(localized: "Einfügen") : String(localized: "Kopieren"))
                if hasText { Hint(keys: "⌥↩", label: String(localized: "Als Text")) }
                Hint(keys: "⌘K", label: String(localized: "Aktionen"))
                Spacer()
                Hint(keys: "␣", label: String(localized: "Zurück"))
            case .palette:
                Hint(keys: "↑↓", label: String(localized: "Wählen"))
                Hint(keys: "↩", label: String(localized: "Ausführen"))
                Spacer()
                Hint(keys: "esc", label: String(localized: "Zurück"))
            case .intelligence(let done):
                if done { Hint(keys: "↩", label: canPaste ? String(localized: "Ergebnis einfügen") : String(localized: "Ergebnis kopieren")) }
                Spacer()
                Hint(keys: "esc", label: String(localized: "Zurück"))
            case .qr:
                Hint(keys: "⌘⇧A", label: String(localized: "Per AirDrop"))
                Spacer()
                Hint(keys: "esc", label: String(localized: "Zurück"))
            case .marked(let count):
                Hint(keys: "↩", label: String(localized: "\(count) als Stapel einfügen"))
                Hint(keys: "⇧↑↓", label: String(localized: "Markieren"))
                Spacer()
                Hint(keys: "esc", label: String(localized: "Aufheben"))
            }
        }
        .animation(.smooth(duration: 0.2), value: mode)
        .padding(.horizontal, 20)
        .frame(height: Metrics.footerHeight)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color.primary.opacity(0.07))
                .frame(height: 0.5)
                .padding(.horizontal, 18)
        }
    }
}

private struct Hint: View {
    let keys: String
    let label: String

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        HStack(spacing: 6) {
            Text(keys)
                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                .padding(.horizontal, 5)
                .frame(minWidth: 18, minHeight: 18)
                .background(shape.fill(Color.primary.opacity(0.06)))
                .overlay(shape.strokeBorder(Color.primary.opacity(0.07), lineWidth: 0.5))
            Text(label)
                .font(.system(size: 11))
        }
        .foregroundStyle(.secondary)
    }
}

enum SymbolNudge {
    case rotate, wiggle
}

extension View {
    /// Kleine Symbolanimation beim Überfahren (ab macOS 15, davor ein Hüpfer).
    @ViewBuilder
    func symbolNudge(_ nudge: SymbolNudge, trigger: Int) -> some View {
        if #available(macOS 15.0, *) {
            switch nudge {
            case .rotate: symbolEffect(.rotate, options: .nonRepeating, value: trigger)
            case .wiggle: symbolEffect(.wiggle, options: .nonRepeating, value: trigger)
            }
        } else {
            symbolEffect(.bounce, value: trigger)
        }
    }
}

struct IconButton: View {
    let symbol: String
    let help: String
    let nudge: SymbolNudge
    let action: () -> Void

    @State private var isHovered = false
    @State private var trigger = 0

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .symbolNudge(nudge, trigger: trigger)
                .foregroundStyle(isHovered ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                .frame(width: 28, height: 28)
                .background(Circle().fill(Color.primary.opacity(isHovered ? 0.07 : 0)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { value in
            withAnimation(.snappy(duration: 0.18)) { isHovered = value }
            if value { trigger += 1 }
        }
        .help(help)
    }
}

/// Erster Klick macht aus dem Papierkorb eine rote Kapsel, erst der zweite löscht.
private struct ClearButton: View {
    let action: () -> Void

    @State private var isArmed = false
    @State private var isHovered = false
    @State private var trigger = 0
    @State private var armToken = 0

    var body: some View {
        Button {
            if isArmed {
                isArmed = false
                action()
            } else {
                isArmed = true
                disarm(after: 3)
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "trash")
                    .font(.system(size: 12, weight: .medium))
                    .symbolNudge(.wiggle, trigger: trigger)
                if isArmed {
                    Text("Alle löschen")
                        .font(.system(size: 11.5, weight: .semibold))
                        .fixedSize()
                        .transition(.blurReplace)
                }
            }
            .foregroundStyle(isArmed ? AnyShapeStyle(Color.white)
                             : isHovered ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
            .padding(.horizontal, isArmed ? 10 : 0)
            .frame(minWidth: 28, minHeight: 28)
            .background(Capsule().fill(isArmed ? Color.red : Color.primary.opacity(isHovered ? 0.07 : 0)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .animation(.smooth(duration: 0.25), value: isArmed)
        .onHover { value in
            withAnimation(.snappy(duration: 0.18)) { isHovered = value }
            if value {
                trigger += 1
                armToken += 1
            } else if isArmed {
                disarm(after: 1.2)
            }
        }
        .help(isArmed ? "Zum Bestätigen erneut klicken" : "Verlauf löschen")
    }

    private func disarm(after seconds: Double) {
        armToken += 1
        let token = armToken
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(seconds))
            if token == armToken { isArmed = false }
        }
    }
}

struct EmptyState: View {
    let query: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: query.isEmpty ? "clipboard" : "magnifyingglass")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(.secondary)
                .padding(.bottom, 6)
            Text(query.isEmpty ? "Noch nichts kopiert" : "Keine Treffer")
                .font(.system(size: 13.5, weight: .semibold))
            Text(query.isEmpty ? String(localized: "Kopiere etwas mit ⌘C – es erscheint hier.") : String(localized: "Für „\(query)“ gibt es nichts im Verlauf."))
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .padding(.horizontal, 30)
        }
        .frame(maxWidth: .infinity)
        .frame(height: Metrics.emptyHeight)
    }
}

struct PermissionBanner: View {
    let action: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 13))
                .foregroundStyle(.orange)
            Text("Zum direkten Einfügen braucht Schnipsel die Freigabe „Bedienungshilfen“.")
                .font(.system(size: 11.5))
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("Erlauben", action: action)
                .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .frame(height: Metrics.bannerHeight - 8)
        .background(RoundedRectangle(cornerRadius: Metrics.rowRadius, style: .continuous)
            .fill(Color.orange.opacity(0.12)))
        .padding(.horizontal, Metrics.inset)
        .padding(.bottom, 8)
    }
}
