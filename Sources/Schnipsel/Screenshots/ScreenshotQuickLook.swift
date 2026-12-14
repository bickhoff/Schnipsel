import AppKit
import Carbon.HIToolbox
@preconcurrency import Quartz

/// Leertaste im Bildschirmfoto-Manager: die Übersicht von macOS, wie im Finder.
/// Sie zeigt das ganze Bildschirmfoto, lässt sich vergrößern und auf Vollbild stellen;
/// ← → blättern in der Reihenfolge, in der die Kacheln gerade angezeigt werden.
@MainActor
final class ScreenshotQuickLook: NSResponder, @preconcurrency QLPreviewPanelDataSource, @preconcurrency QLPreviewPanelDelegate {
    private let library: ScreenshotLibrary
    private var items: [URL] = []

    init(library: ScreenshotLibrary) {
        self.library = library
        super.init()
    }

    required init?(coder: NSCoder) { fatalError("nicht benutzt") }

    var isVisible: Bool { QLPreviewPanel.sharedPreviewPanelExists() && QLPreviewPanel.shared().isVisible }

    /// Öffnet die Übersicht für die gewählte Kachel oder schließt sie wieder.
    func toggle(in window: NSWindow) {
        if isVisible {
            QLPreviewPanel.shared().orderOut(nil)
            return
        }
        guard let selection = library.selection else { return }
        let order = library.previewOrder.isEmpty ? [selection] : library.previewOrder
        items = order.map { URL(fileURLWithPath: $0) }
        // Die Übersicht fragt die Responder-Kette des Fensters, wer sie steuert.
        if window.nextResponder !== self {
            nextResponder = window.nextResponder
            window.nextResponder = self
        }
        let panel = QLPreviewPanel.shared()!
        panel.makeKeyAndOrderFront(nil)
        panel.reloadData()
        panel.currentPreviewItemIndex = order.firstIndex(of: selection) ?? 0
    }

    // MARK: Responder-Kette
    // Diese Methoden stammen aus einer Kategorie auf NSObject und sind daher nicht isoliert;
    // die Übersicht ruft sie aber immer auf dem Hauptthread auf.

    nonisolated override func acceptsPreviewPanelControl(_ panel: QLPreviewPanel!) -> Bool { true }

    nonisolated override func beginPreviewPanelControl(_ panel: QLPreviewPanel!) {
        MainActor.assumeIsolated {
            panel.dataSource = self
            panel.delegate = self
        }
    }

    nonisolated override func endPreviewPanelControl(_ panel: QLPreviewPanel!) {
        MainActor.assumeIsolated {
            // Die zuletzt gezeigte Kachel bleibt gewählt.
            if items.indices.contains(panel.currentPreviewItemIndex) {
                library.selection = items[panel.currentPreviewItemIndex].path
            }
            panel.dataSource = nil
            panel.delegate = nil
        }
    }

    // MARK: QLPreviewPanelDataSource

    func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int { items.count }

    func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> (any QLPreviewItem)! {
        items[index] as NSURL
    }

    // MARK: QLPreviewPanelDelegate

    /// ← → blättern, wie in der Kachelansicht.
    func previewPanel(_ panel: QLPreviewPanel!, handle event: NSEvent!) -> Bool {
        guard event.type == .keyDown else { return false }
        let step = switch Int(event.keyCode) {
        case kVK_LeftArrow, kVK_UpArrow: -1
        case kVK_RightArrow, kVK_DownArrow: 1
        default: 0
        }
        guard step != 0 else { return false }
        let next = panel.currentPreviewItemIndex + step
        if items.indices.contains(next) {
            panel.currentPreviewItemIndex = next
            library.selection = items[next].path
        }
        return true
    }
}
