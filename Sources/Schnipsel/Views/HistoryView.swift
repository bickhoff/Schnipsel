import AppKit
import Observation
import SchnipselCore
import SwiftUI

/// Flüchtiger Zustand des Panels.
@MainActor
@Observable
final class PanelModel {
    var isShown = false
    /// Was gerade angezeigt wird: alles oder die Suchtreffer, Angeheftete zuerst.
    var displayed: [ClipItem] = []
    var totalCount = 0
    var query = ""
    var selection = 0
    var pastingID: ClipItem.ID?
    /// Zeile unter dem Mauszeiger.
    var hovered: Int?
    /// Waagrechte Zeigerposition über der Liste, für den Lichtreflex der Linse.
    var pointerX: CGFloat?
    var canPaste = true
    var isPaused = false

    // Höhe und Scrollen
    /// Gewünschte Listenhöhe; sie wächst beim Scrollen von `baseListHeight` bis `maxListHeight`.
    var listHeight: CGFloat = 0
    var baseListHeight: CGFloat = 0
    var maxListHeight: CGFloat = 0
    var scrollOffset: CGFloat = 0
    var isScrolling = false
    /// Unter der Einfügemarke ist kein Platz: dann wächst das Panel nach oben.
    var growsUp = false
    var fromCaret = false

    // Vorschau
    var previewID: ClipItem.ID?
    var previewText = ""
    var previewImage: NSImage?
    /// Lage der erkannten Zeilen; `nil`, solange sie noch ermittelt wird.
    var previewLines: [RecognizedLine]?
    var previewHeight: CGFloat = 340

    // Werkzeuge
    /// Für den Einfüge-Stapel markiert, in Reihenfolge.
    var marked: [ClipItem.ID] = []
    /// Touch ID wurde in dieser Sitzung bestätigt.
    var unlocked = false
    var palette: PaletteState?
    var ai: AIState?
    var qrImage: NSImage?
    /// Kurz eingeblendeter Hinweis, etwa „Motiv wird freigestellt …“.
    var toast: String?
    /// Frisch freigestelltes Motiv – die Vorschau zeigt es mit Glanz.
    var liftedID: ClipItem.ID?

    /// Ein Overlay (Palette, KI, QR) liegt über der Liste.
    var hasOverlay: Bool { palette != nil || ai != nil || qrImage != nil }

    var contentHeight: CGFloat { Metrics.listHeight(rows: displayed.count) }

    /// Tatsächlich sichtbare Höhe des Listenbereichs.
    var visibleListHeight: CGFloat {
        if displayed.isEmpty { return Metrics.emptyHeight }
        let list = min(listHeight, contentHeight)
        return previewID == nil && !hasOverlay ? list : max(list, previewHeight)
    }

    var selectedItem: ClipItem? {
        displayed.indices.contains(selection) ? displayed[selection] : nil
    }

    var previewItem: ClipItem? {
        guard let previewID else { return nil }
        return displayed.first { $0.id == previewID }
    }
}

struct PanelActions {
    var paste: (Int) -> Void = { _ in }
    var delete: (ClipItem.ID) -> Void = { _ in }
    var togglePin: (ClipItem.ID) -> Void = { _ in }
    /// Zeigerposition in der Liste, `nil` beim Verlassen.
    var hover: (CGPoint?) -> Void = { _ in }
    var clear: () -> Void = {}
    var dismiss: () -> Void = {}
    var openSettings: () -> Void = {}
    var requestPermission: () -> Void = {}
    var dragProvider: (ClipItem) -> NSItemProvider = { _ in NSItemProvider() }
    var perform: (ClipAction) -> Void = { _ in }
    var importFromCamera: () -> Void = {}
    var cameraView: NSView?
}

struct HistoryView: View {
    let store: HistoryStore
    let model: PanelModel
    let actions: PanelActions

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let shown = model.isShown
        let settled = shown || reduceMotion
        // Am Textcursor wächst das Panel aus der Einfügemarke heraus.
        let anchor: UnitPoint = switch (model.growsUp, model.fromCaret) {
        case (false, false): .top
        case (false, true): .topLeading
        case (true, false): .bottom
        case (true, true): .bottomLeading
        }
        let shape = RoundedRectangle(cornerRadius: Metrics.radius, style: .continuous)

        ZStack(alignment: model.growsUp ? .bottom : .top) {
            // Ein Klick neben das Panel schließt es.
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(perform: actions.dismiss)

            content
                .frame(width: Metrics.width)
                // Unschärfe nur auf dem Inhalt, das Glas selbst bleibt scharf.
                .opacity(shown ? 1 : 0)
                .blur(radius: settled ? 0 : 5)
                .modifier(GlassSurface(cornerRadius: Metrics.radius))
                .contentShape(shape)
                // Kurz und ohne Nachfedern: leicht wachsen und einschweben.
                .scaleEffect(settled ? 1 : 0.965, anchor: anchor)
                .offset(y: settled ? 0 : (model.growsUp ? 8 : -8))
                .animation(shown ? .smooth(duration: 0.24) : .smooth(duration: 0.14), value: shown)
                .padding(Metrics.margin)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: model.growsUp ? .bottom : .top)
    }

    private var content: some View {
        VStack(spacing: 0) {
            Header(query: model.query, matches: model.displayed.count, total: model.totalCount,
                   isPaused: model.isPaused, actions: actions)
                .background(alignment: .topLeading) {
                    // Unsichtbarer Anker für das iPhone-Kamera-Menü.
                    if let cameraView = actions.cameraView {
                        HostedView(view: cameraView).frame(width: 1, height: 1)
                    }
                }
            if !model.canPaste {
                PermissionBanner(action: actions.requestPermission)
            }
            ListArea(store: store, model: model, actions: actions)
            Footer(mode: footerMode, count: model.displayed.count, canPaste: model.canPaste)
        }
    }

    private var footerMode: Footer.Mode {
        if model.palette != nil { return .palette }
        if let ai = model.ai { if case .done = ai { return .intelligence(done: true) } else { return .intelligence(done: false) } }
        if model.qrImage != nil { return .qr }
        if !model.marked.isEmpty { return .marked(model.marked.count) }
        guard let item = model.previewItem else { return .list }
        return .preview(hasText: item.recognizedText != nil || item.mathResult != nil)
    }
}

/// Eigene Ansicht, damit ein Scroll-Schritt nur die Liste neu berechnet, nicht Kopf- und Fußzeile.
private struct ListArea: View {
    let store: HistoryStore
    let model: PanelModel
    let actions: PanelActions

    var body: some View {
        let height = model.visibleListHeight
        let rowCenter = Metrics.rowTop(model.selection) - model.scrollOffset + Metrics.rowHeight / 2
        let anchor = UnitPoint(x: 0.5, y: min(1, max(0, rowCenter / max(1, height))))
        let isPreviewing = model.previewID != nil || model.hasOverlay

        return ZStack(alignment: .top) {
            if model.displayed.isEmpty {
                EmptyState(query: model.query)
            } else {
                ClipList(store: store, model: model, actions: actions)
                    .blur(radius: isPreviewing ? 12 : 0)
                    .opacity(isPreviewing ? 0.18 : 1)
                    .allowsHitTesting(!isPreviewing)
            }
            if let item = model.previewItem, !model.hasOverlay {
                // Die Karte wächst aus der gewählten Zeile heraus.
                PreviewCard(item: item, text: model.previewText, image: model.previewImage, lines: model.previewLines,
                            isRecognizing: store.recognizing.contains(item.fingerprint),
                            isLifted: model.liftedID == item.id, perform: actions.perform)
                    .transition(.scale(scale: 0.86, anchor: anchor).combined(with: .opacity))
            }
            if let palette = model.palette {
                PaletteView(state: palette, perform: actions.perform)
                    .transition(.scale(scale: 0.92, anchor: anchor).combined(with: .opacity))
            }
            if let ai = model.ai, let item = model.selectedItem {
                IntelligenceCard(state: ai, original: item.text)
                    .transition(.scale(scale: 0.92, anchor: anchor).combined(with: .opacity))
            }
            if let qr = model.qrImage, let item = model.selectedItem {
                QRCard(image: qr, caption: item.preview)
                    .transition(.scale(scale: 0.92, anchor: anchor).combined(with: .opacity))
            }
            if let toast = model.toast {
                Label(toast, systemImage: "sparkles")
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(.ultraThickMaterial))
                    .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(height: height, alignment: .top)
    }
}

private struct ClipList: View {
    let store: HistoryStore
    let model: PanelModel
    let actions: PanelActions

    private struct Slot: Identifiable {
        let index: Int
        let item: ClipItem
        var id: ClipItem.ID { item.id }
    }

    var body: some View {
        let items = model.displayed
        let height = model.visibleListHeight
        let offset = model.scrollOffset
        let query = SearchQuery(model.query)
        let pinnedCount = items.prefix { $0.isPinned }.count
        // Gezeichnet werden nur die sichtbaren Zeilen – auch bei Tausenden Einträgen.
        let first = max(0, Int((offset - Metrics.listPadding) / Metrics.rowStep) - 1)
        let last = min(items.count - 1, Int((offset + height) / Metrics.rowStep) + 1)
        let slots = first <= last ? (first...last).map { Slot(index: $0, item: items[$0]) } : []

        ZStack(alignment: .top) {
            SelectionLens(model: model, itemCount: items.count)
            ForEach(slots) { slot in
                row(slot, query: query, separator: slot.index == pinnedCount - 1 && pinnedCount < items.count)
                    .offset(y: Metrics.rowTop(slot.index) - offset)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height, alignment: .top)
        .contentShape(Rectangle())
        // Ein Tracker für die ganze Liste statt einer pro Zeile.
        .onContinuousHover(coordinateSpace: .local) { phase in
            switch phase {
            case .active(let point): actions.hover(point)
            case .ended: actions.hover(nil)
            }
        }
        .padding(.horizontal, Metrics.inset)
        .mask(EdgeFade(top: offset > 1, bottom: offset + height < model.contentHeight - 1))
        .overlay(alignment: .topTrailing) {
            ScrollIndicator(height: height, content: model.contentHeight, offset: offset, isVisible: model.isScrolling)
        }
    }

    private func row(_ slot: Slot, query: SearchQuery, separator: Bool) -> some View {
        let item = slot.item
        let isPasting = model.pastingID == item.id
        let isDimmed = model.pastingID != nil && !isPasting
        return ClipRow(
            item: item,
            index: slot.index,
            query: query,
            thumbnailURL: store.blobURL(for: item),
            isSelected: model.selection == slot.index,
            isHovered: model.hovered == slot.index,
            isPasting: isPasting,
            isRecognizing: store.recognizing.contains(item.fingerprint),
            markOrder: model.marked.firstIndex(of: item.id).map { $0 + 1 },
            isUnlocked: model.unlocked,
            showsSeparator: separator,
            onPaste: { actions.paste(slot.index) },
            onDelete: { actions.delete(item.id) },
            onPin: { actions.togglePin(item.id) },
            dragProvider: { actions.dragProvider(item) }
        )
        .equatable()
        .opacity(isDimmed ? 0.3 : 1)
        .animation(.easeOut(duration: 0.12), value: isDimmed)
        .modifier(RiseIn(index: slot.index, isShown: model.isShown))
        .transition(.dissolve)
    }
}

/// Weicher Rand oben und unten, sobald dort weitere Einträge liegen.
private struct EdgeFade: View {
    let top: Bool
    let bottom: Bool

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.black.opacity(top ? 0 : 1), .black], startPoint: .top, endPoint: .bottom)
                .frame(height: 16)
            Color.black
            LinearGradient(colors: [.black, .black.opacity(bottom ? 0 : 1)], startPoint: .top, endPoint: .bottom)
                .frame(height: 16)
        }
    }
}

private struct ScrollIndicator: View {
    let height: CGFloat
    let content: CGFloat
    let offset: CGFloat
    let isVisible: Bool

    var body: some View {
        if content > height + 1 {
            let thumb = max(28, height * height / content)
            let position = (height - thumb) * min(1, max(0, offset / (content - height)))
            Capsule()
                .fill(Color.primary.opacity(0.28))
                .frame(width: 4, height: thumb)
                .offset(x: -3, y: position)
                .opacity(isVisible ? 1 : 0)
                .animation(.easeOut(duration: 0.3), value: isVisible)
                .allowsHitTesting(false)
        }
    }
}

/// Beim Öffnen steigen die Zeilen kurz versetzt auf, ohne Nachfedern.
struct RiseIn: ViewModifier {
    let index: Int
    let isShown: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let settled = isShown || reduceMotion
        let delay = 0.03 + Double(min(index, 9)) * 0.012
        content
            .opacity(isShown ? 1 : 0)
            .offset(y: settled ? 0 : 8)
            .animation(isShown ? .smooth(duration: 0.22).delay(delay) : .easeIn(duration: 0.08), value: isShown)
    }
}

extension AnyTransition {
    /// Löst sich weich auf, statt einfach zu verschwinden.
    static var dissolve: AnyTransition {
        .modifier(active: Dissolve(amount: 1), identity: Dissolve(amount: 0))
    }
}

private struct Dissolve: ViewModifier {
    let amount: CGFloat

    func body(content: Content) -> some View {
        content
            .opacity(1 - amount)
            .scaleEffect(1 - amount * 0.08)
            .blur(radius: amount * 8)
    }
}

/// Bindet eine vorhandene AppKit-Ansicht ein (für das iPhone-Kamera-Menü).
struct HostedView: NSViewRepresentable {
    let view: NSView
    func makeNSView(context: Context) -> NSView { view }
    func updateNSView(_ nsView: NSView, context: Context) {}
}
