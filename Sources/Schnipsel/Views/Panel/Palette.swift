import AppKit
import SchnipselCore
import SwiftUI

/// Was man mit einem Eintrag tun kann (⌘K).
enum ClipAction: Hashable, Identifiable {
    case intelligence(IntelligenceTask)
    case pasteResult(String)
    case liftSubject
    case qrCode
    case airDrop
    case calendar(Date, TimeInterval, String)
    case map(String)
    case call(String)
    case open(URL)
    case pin(isPinned: Bool)
    case lock(isLocked: Bool)
    case delete

    var id: String { "\(self)" }

    var title: String {
        switch self {
        case .intelligence(let task): task.title
        case .pasteResult(let result): String(localized: "Ergebnis einfügen: \(result)")
        case .liftSubject: String(localized: "Motiv freistellen")
        case .qrCode: String(localized: "Als QR-Code zeigen")
        case .airDrop: String(localized: "Per AirDrop senden")
        case .calendar(let date, _, _): String(localized: "Termin anlegen: \(date.formatted(date: .abbreviated, time: .shortened))")
        case .map(let address): String(localized: "In Karten zeigen: \(address)")
        case .call(let number): String(localized: "Anrufen: \(number)")
        case .open(let url): String(localized: "Öffnen: \(url.host() ?? url.absoluteString)")
        case .pin(let isPinned): isPinned ? String(localized: "Lösen") : String(localized: "Anheften")
        case .lock(let isLocked): isLocked ? String(localized: "Entsperren") : String(localized: "Mit Touch ID sperren")
        case .delete: String(localized: "Aus dem Verlauf entfernen")
        }
    }

    var symbol: String {
        switch self {
        case .intelligence(let task): task.symbol
        case .pasteResult: "equal.circle"
        case .liftSubject: "person.crop.rectangle.badge.plus"
        case .qrCode: "qrcode"
        case .airDrop: "airplayaudio"
        case .calendar: "calendar.badge.plus"
        case .map: "map"
        case .call: "phone"
        case .open: "safari"
        case .pin(let isPinned): isPinned ? "pin.slash" : "pin"
        case .lock(let isLocked): isLocked ? "lock.open" : "lock"
        case .delete: "trash"
        }
    }

    var shortcut: String? {
        switch self {
        case .liftSubject: "⌘F"
        case .qrCode: "⌘J"
        case .airDrop: "⌘⇧A"
        case .pasteResult: "⌥↩"
        case .pin: "⌘P"
        case .lock: "⌘L"
        case .delete: "⌫"
        default: nil
        }
    }

    var section: String {
        switch self {
        case .intelligence: "Apple Intelligence"
        case .pasteResult, .calendar, .map, .call, .open: String(localized: "Erkannt")
        case .liftSubject, .qrCode, .airDrop: String(localized: "Werkzeuge")
        case .pin, .lock, .delete: String(localized: "Eintrag")
        }
    }
}

struct PaletteState {
    var actions: [ClipAction]
    var selection = 0
    var query = ""
    var notice: String?

    var filtered: [ClipAction] {
        let search = SearchQuery(query)
        guard !search.isEmpty else { return actions }
        return actions.filter { search.matches(key: SearchQuery.fold($0.title + " " + $0.section)) }
    }
}

enum AIState: Equatable {
    case running(IntelligenceTask)
    case done(IntelligenceTask, String)
    case failed(String)
}

/// Die Befehlsliste: gruppiert, mit Tastatur bedienbar, filterbar durch Tippen.
struct PaletteView: View {
    let state: PaletteState
    let perform: (ClipAction) -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let actions = state.filtered
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "command")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                Text(state.query.isEmpty ? String(localized: "Aktion wählen oder tippen zum Filtern") : state.query)
                    .font(.system(size: 13, weight: state.query.isEmpty ? .regular : .medium))
                    .foregroundStyle(state.query.isEmpty ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.primary))
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 4)

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(actions.enumerated()), id: \.element.id) { index, action in
                            if index == 0 || actions[index - 1].section != action.section {
                                Text(action.section)
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(action.section == "Apple Intelligence" ? AnyShapeStyle(IntelligenceGlow.gradient) : AnyShapeStyle(.secondary))
                                    .padding(.horizontal, 12)
                                    .padding(.top, index == 0 ? 0 : 8)
                            }
                            row(action, isSelected: index == state.selection)
                                .id(action.id)
                                .onTapGesture { perform(action) }
                        }
                        if actions.isEmpty {
                            Text("Keine passende Aktion")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .padding(12)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.bottom, 8)
                }
                .scrollIndicators(.never)
                .onChange(of: state.selection) {
                    if actions.indices.contains(state.selection) {
                        withAnimation(.smooth(duration: 0.15)) { proxy.scrollTo(actions[state.selection].id) }
                    }
                }
            }
            if let notice = state.notice {
                Text(notice)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
            }
        }
        .modifier(CardSurface())
    }

    private func row(_ action: ClipAction, isSelected: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return HStack(spacing: 10) {
            Image(systemName: action.symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(isSelected ? AnyShapeStyle(Color.white) : AnyShapeStyle(Color.accentColor))
                .frame(width: 26, height: 26)
                .background(shape.fill(isSelected ? Color.accentColor : Color.accentColor.opacity(0.12)))
            Text(action.title)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 8)
            if let shortcut = action.shortcut {
                Text(shortcut)
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(shape.fill(isSelected ? Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.07) : .clear))
        .contentShape(shape)
        .animation(.smooth(duration: 0.15), value: isSelected)
    }
}

/// Apples Farben für „Apple Intelligence arbeitet“.
enum IntelligenceGlow {
    static let colors: [Color] = [
        Color(red: 0.98, green: 0.55, blue: 0.25), Color(red: 0.95, green: 0.32, blue: 0.55),
        Color(red: 0.62, green: 0.38, blue: 0.98), Color(red: 0.25, green: 0.58, blue: 1.0),
        Color(red: 0.98, green: 0.55, blue: 0.25),
    ]
    static let gradient = LinearGradient(colors: Array(colors.prefix(4)), startPoint: .leading, endPoint: .trailing)
}

/// Ergebnis von Apple Intelligence. Solange es rechnet, kreist ein farbiger Lichtrand.
struct IntelligenceCard: View {
    let state: AIState
    let original: String

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Metrics.rowRadius, style: .continuous)
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(IntelligenceGlow.gradient)
                    .symbolEffect(.pulse, isActive: isRunning)
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
            }
            switch state {
            case .running:
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(0..<4, id: \.self) { line in
                        ShimmerLine(width: [1, 0.92, 0.97, 0.6][line], delay: Double(line) * 0.12)
                    }
                }
                .transition(.opacity)
            case .done(_, let result):
                ScrollView {
                    Text(result)
                        .font(.system(size: 13.5))
                        .lineSpacing(3)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .transition(.blurReplace)
            case .failed(let message):
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Text("Vorher: \(original.split(whereSeparator: \.isWhitespace).joined(separator: " "))")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .lineLimit(2)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .modifier(CardSurface())
        .overlay {
            if isRunning {
                RotatingGlow(shape: shape)
                    .padding(.horizontal, Metrics.inset)
                    .padding(.vertical, 4)
                    .transition(.opacity)
            }
        }
        .animation(.smooth(duration: 0.35), value: state)
    }

    private var isRunning: Bool {
        if case .running = state { return true }
        return false
    }

    private var title: String {
        switch state {
        case .running(let task): "\(task.title) …"
        case .done(let task, _): task.title
        case .failed: String(localized: "Hat nicht geklappt")
        }
    }
}

/// Ein Lichtrand in Apples Intelligence-Farben, der um die Karte kreist.
private struct RotatingGlow: View {
    let shape: RoundedRectangle

    var body: some View {
        TimelineView(.animation) { context in
            let angle = Angle.degrees(context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3) * 120)
            let gradient = AngularGradient(colors: IntelligenceGlow.colors, center: .center, angle: angle)
            ZStack {
                shape.strokeBorder(gradient, lineWidth: 2.5)
                shape.strokeBorder(gradient, lineWidth: 8).blur(radius: 10).opacity(0.7)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct ShimmerLine: View {
    let width: CGFloat
    let delay: Double

    var body: some View {
        TimelineView(.animation) { context in
            let phase = (context.date.timeIntervalSinceReferenceDate + delay).truncatingRemainder(dividingBy: 1.4) / 1.4
            GeometryReader { geometry in
                Capsule()
                    .fill(Color.primary.opacity(0.08))
                    .overlay {
                        LinearGradient(colors: [.clear, Color.primary.opacity(0.14), .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: geometry.size.width * 0.4)
                            .offset(x: (phase * 1.8 - 0.6) * geometry.size.width)
                    }
                    .clipShape(Capsule())
                    .frame(width: geometry.size.width * width)
            }
            .frame(height: 11)
        }
    }
}

/// QR-Code zum Abfotografieren.
struct QRCard: View {
    let image: NSImage
    let caption: String
    @State private var isShown = false

    var body: some View {
        HStack(spacing: 22) {
            Image(nsImage: image)
                .interpolation(.none)
                .resizable()
                .scaledToFit()
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white))
                .frame(width: 190, height: 190)
                .shadow(color: .black.opacity(0.2), radius: 14, y: 6)
                .scaleEffect(isShown ? 1 : 0.8)
                .blur(radius: isShown ? 0 : 8)
            VStack(alignment: .leading, spacing: 8) {
                Label("Mit dem iPhone scannen", systemImage: "iphone.gen3")
                    .font(.system(size: 14, weight: .semibold))
                Text("Kamera-App öffnen und auf den Code richten – der Inhalt erscheint auf dem iPhone.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                Text(caption)
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .lineLimit(3)
                    .padding(.top, 4)
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .modifier(CardSurface())
        .onAppear { withAnimation(.spring(duration: 0.45, bounce: 0.2)) { isShown = true } }
    }
}

/// Karte über der Liste, wie die Vorschau.
struct CardSurface: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let dark = colorScheme == .dark
        let shape = RoundedRectangle(cornerRadius: Metrics.rowRadius, style: .continuous)
        content
            .background(shape.fill(Color.white.opacity(dark ? 0.08 : 0.62)))
            .overlay(shape.strokeBorder(Color.white.opacity(dark ? 0.16 : 0.95), lineWidth: 1))
            .clipShape(shape)
            .shadow(color: .black.opacity(dark ? 0.32 : 0.1), radius: 14, y: 6)
            .padding(.horizontal, Metrics.inset)
            .padding(.vertical, 4)
    }
}
