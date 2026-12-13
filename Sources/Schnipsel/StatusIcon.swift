import AppKit
import Observation
import SwiftUI

@MainActor
@Observable
final class StatusIconModel {
    /// Zählt Kopiervorgänge; jede Änderung lässt das Symbol kurz hüpfen.
    var captures = 0
    var isRecognizing = false
    var isPaused = false
}

/// Das Menüleisten-Symbol: hüpft beim Kopieren und trägt einen pulsierenden Punkt, solange Text erkannt wird.
struct StatusIconView: View {
    let model: StatusIconModel
    @State private var glow = false

    var body: some View {
        Image(systemName: model.isPaused ? "pause.circle" : "list.clipboard")
            .font(.system(size: 14, weight: .medium))
            .symbolEffect(.bounce.down, value: model.captures)
            .overlay(alignment: .topTrailing) {
                if model.isRecognizing {
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: 5, height: 5)
                        .opacity(glow ? 1 : 0.35)
                        .offset(x: 3, y: -2)
                        .onAppear {
                            withAnimation(.easeInOut(duration: 0.6).repeatForever()) { glow = true }
                        }
                        .onDisappear { glow = false }
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .animation(.smooth(duration: 0.2), value: model.isRecognizing)
            .frame(width: 22, height: 22)
    }
}

/// Lässt Klicks zum Menüleisten-Knopf durch.
final class PassthroughHostingView<Content: View>: NSHostingView<Content> {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
