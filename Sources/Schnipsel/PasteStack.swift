import AppKit
import Carbon.HIToolbox
import Observation
import SchnipselCore
import SwiftUI

@MainActor
@Observable
final class StackHUDModel {
    var total = 0
    var done = 0
    var next: String?
    var isFinished = false
    var isShown = false
}

/// Einfüge-Stapel: Mehrere Einträge nacheinander – jedes ⌘V fügt den nächsten ein.
/// Solange er läuft, legt Schnipsel beim ⌘V kurz vorher den nächsten Eintrag in die Zwischenablage.
@MainActor
final class PasteStack {
    let model = StackHUDModel()
    /// Schreibt einen Eintrag in die Zwischenablage (kümmert sich um Passwörter, Formatierung usw.).
    var write: (ClipItem) -> Bool = { _ in false }
    var onPasted: (ClipItem) -> Void = { _ in }

    private let tap = KeyTap()
    private var queue: [ClipItem] = []
    private var panel: NSPanel?
    private var idleTimer: DispatchWorkItem?

    var isActive: Bool { !queue.isEmpty }

    init() {
        tap.handler = { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) ?? false }
        }
    }

    /// `items[0]` ist schon eingefügt, der Rest folgt mit jedem ⌘V.
    func start(_ items: [ClipItem], near caret: NSRect?) {
        guard items.count > 1, tap.start() else { return }
        queue = Array(items.dropFirst())
        model.total = items.count
        model.done = 1
        model.next = queue.first.map(Self.label)
        model.isFinished = false
        showPanel(near: caret)
        restartIdleTimer()
    }

    func stop(animated: Bool = true) {
        tap.stop()
        queue.removeAll()
        idleTimer?.cancel()
        guard animated, let panel else { return hidePanel() }
        model.isFinished = true
        model.next = nil
        _ = panel
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
            MainActor.assumeIsolated { self?.hidePanel() }
        }
    }

    private func handle(_ event: NSEvent) -> Bool {
        // Unser eigenes ⌘V (Paster) zählt nicht.
        if event.cgEvent?.getIntegerValueField(.eventSourceUserData) == Paster.marker { return false }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if Int(event.keyCode) == kVK_Escape {
            stop()
            return false
        }
        guard Int(event.keyCode) == kVK_ANSI_V, flags == .command, !event.isARepeat, let next = queue.first else { return false }
        // Synchron, bevor die App das ⌘V bearbeitet.
        guard write(next) else { return false }
        queue.removeFirst()
        onPasted(next)
        withAnimation(.smooth(duration: 0.3)) {
            model.done += 1
            model.next = queue.first.map(Self.label)
        }
        restartIdleTimer()
        if queue.isEmpty {
            // Das letzte ⌘V muss noch durch, danach endet der Stapel.
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated { self?.stop() }
            }
        }
        return false
    }

    private func restartIdleTimer() {
        idleTimer?.cancel()
        let work = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.stop() } }
        idleTimer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 120, execute: work)
    }

    private static func label(_ item: ClipItem) -> String {
        if item.isLocked { return item.isSecret ? "Passwort" : "Gesperrter Eintrag" }
        return String(item.preview.prefix(40))
    }

    private func showPanel(near caret: NSRect?) {
        let size = NSSize(width: 320, height: 64)
        let panel = self.panel ?? {
            let panel = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                                styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.level = .statusBar
            panel.ignoresMouseEvents = true
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
            panel.contentView = NSHostingView(rootView: StackHUD(model: model))
            return panel
        }()
        self.panel = panel
        let anchor = caret.map { NSPoint(x: $0.midX, y: $0.midY) } ?? NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(anchor, $0.frame, false) } ?? NSScreen.main
        let area = screen?.visibleFrame ?? .zero
        var origin = caret.map { NSPoint(x: $0.minX - 20, y: $0.minY - size.height - 8) }
            ?? NSPoint(x: area.midX - size.width / 2, y: area.maxY - size.height - 12)
        origin.x = min(max(origin.x, area.minX + 8), area.maxX - size.width - 8)
        origin.y = min(max(origin.y, area.minY + 8), area.maxY - size.height - 8)
        panel.setFrame(NSRect(origin: origin, size: size), display: false)
        panel.orderFrontRegardless()
        model.isShown = false
        DispatchQueue.main.async { [model] in
            MainActor.assumeIsolated { withAnimation(.smooth(duration: 0.3)) { model.isShown = true } }
        }
    }

    private func hidePanel() {
        withAnimation(.easeIn(duration: 0.18)) { model.isShown = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, !self.isActive else { return }
                self.panel?.orderOut(nil)
            }
        }
    }
}

/// Schwebende Anzeige: „2 von 4 · Nächstes: …“ mit Fortschrittspunkten.
private struct StackHUD: View {
    let model: StackHUDModel

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().stroke(Color.primary.opacity(0.12), lineWidth: 3)
                Circle()
                    .trim(from: 0, to: CGFloat(model.done) / CGFloat(max(model.total, 1)))
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: model.isFinished ? "checkmark" : "square.stack.3d.up.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .contentTransition(.symbolEffect(.replace))
            }
            .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(model.isFinished ? "Stapel eingefügt" : "Einfüge-Stapel · weiter mit ⌘V")
                    .font(.system(size: 12, weight: .semibold))
                Text(model.next.map { "Nächstes: \($0)" } ?? "Alle Einträge sind eingefügt.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Text("\(model.done)/\(model.total)")
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(model.done)))
        }
        .padding(.horizontal, 14)
        .frame(width: 320, height: 64)
        .modifier(GlassSurface(cornerRadius: 22))
        .scaleEffect(model.isShown ? 1 : 0.9)
        .opacity(model.isShown ? 1 : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
