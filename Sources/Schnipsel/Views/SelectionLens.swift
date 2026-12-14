import SwiftUI

/// Die vordere Kante eilt voraus, die hintere zieht nach.
private let leadSpring = Spring(response: 0.18, dampingRatio: 0.9)
private let trailSpring = Spring(response: 0.3, dampingRatio: 0.96)

/// Die Auswahl als Glaslinse. Ihre beiden Kanten federn unterschiedlich schnell,
/// so fließt die Linse wie ein Tropfen von Zeile zu Zeile.
struct SelectionLens: View {
    let model: PanelModel
    let itemCount: Int

    @State private var motion = LensMotion()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let pointerX = model.pointerX
        let isPasting = model.pastingID != nil
        let scrollOffset = Double(model.scrollOffset)

        // Läuft nur, solange sich die Linse bewegt.
        TimelineView(.animation(minimumInterval: nil, paused: motion.isResting)) { context in
            let edges = motion.edges(at: context.date.timeIntervalSinceReferenceDate)
            LensBody(height: edges.bottom - edges.top, pointerX: pointerX, isPasting: isPasting)
                .offset(y: edges.top)
        }
        // Außerhalb der Zeitleiste: Die Linse wandert beim Scrollen starr mit den Zeilen,
        // auch während die Zeitleiste ruht.
        .offset(y: -scrollOffset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .opacity(itemCount > 0 ? 1 : 0)
        .modifier(RiseIn(index: model.selection, isShown: model.isShown))
        .allowsHitTesting(false)
        .onAppear { motion.jump(to: Self.edges(for: model.selection)) }
        .onChange(of: model.selection) {
            let target = Self.edges(for: model.selection)
            // Während des Scrollens springt die Linse, statt hinterherzufedern.
            if model.isShown && !reduceMotion && !model.isScrolling {
                motion.move(to: target, at: Date.timeIntervalSinceReferenceDate)
            } else {
                motion.jump(to: target)
            }
        }
    }

    static func edges(for index: Int) -> LensMotion.Edges {
        let top = Double(Metrics.rowTop(index))
        return LensMotion.Edges(top: top, bottom: top + Double(Metrics.rowHeight))
    }
}

/// Zwei unabhängige Federn, analytisch berechnet und jederzeit umlenkbar.
@MainActor
@Observable
final class LensMotion {
    struct Edges: Equatable {
        var top: Double
        var bottom: Double
    }

    private struct Edge {
        var from: Double
        var to: Double
        var velocity = 0.0
        var start: TimeInterval = 0
        var spring = trailSpring

        init(_ value: Double) {
            from = value
            to = value
        }

        func value(at time: TimeInterval) -> Double {
            from + spring.value(target: to - from, initialVelocity: velocity, time: max(0, time - start))
        }

        func speed(at time: TimeInterval) -> Double {
            spring.velocity(target: to - from, initialVelocity: velocity, time: max(0, time - start))
        }

        /// Übernimmt Position und Schwung, damit schnelle Wechsel nahtlos weiterfließen.
        mutating func retarget(to target: Double, spring newSpring: Spring, at time: TimeInterval) {
            let current = value(at: time)
            velocity = speed(at: time)
            from = current
            to = target
            start = time
            spring = newSpring
        }
    }

    private var top = Edge(0)
    private var bottom = Edge(0)
    private(set) var isResting = true
    @ObservationIgnored private var restToken = 0

    func jump(to edges: Edges) {
        top = Edge(edges.top)
        bottom = Edge(edges.bottom)
        isResting = true
    }

    func move(to edges: Edges, at time: TimeInterval) {
        let downward = edges.top > top.to
        top.retarget(to: edges.top, spring: downward ? trailSpring : leadSpring, at: time)
        bottom.retarget(to: edges.bottom, spring: downward ? leadSpring : trailSpring, at: time)
        isResting = false

        restToken += 1
        let token = restToken
        DispatchQueue.main.asyncAfter(deadline: .now() + trailSpring.settlingDuration + 0.1) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.restToken == token else { return }
                self.isResting = true
            }
        }
    }

    func edges(at time: TimeInterval) -> Edges {
        guard !isResting else { return Edges(top: top.to, bottom: bottom.to) }
        let upper = top.value(at: time)
        let lower = max(bottom.value(at: time), upper + Double(Metrics.rowHeight) * 0.55)
        return Edges(top: upper, bottom: lower)
    }
}

private struct LensBody: View {
    let height: Double
    let pointerX: CGFloat?
    let isPasting: Bool

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let dark = colorScheme == .dark
        let shape = RoundedRectangle(cornerRadius: Metrics.rowRadius, style: .continuous)
        let width = Metrics.width - 2 * Metrics.inset
        // Der Lichtreflex sitzt an der Oberkante, dort wo der Zeiger ist.
        let glint = UnitPoint(x: (pointerX ?? width * 0.28) / width, y: 0)
        // Gedehnt wird die Linse etwas schmaler, wie ein Tropfen.
        let stretch = min(1, max(0, height / Metrics.rowHeight - 1))

        shape
            .fill(Color.white.opacity(dark ? 0.1 : 0.6))
            .overlay {
                shape.fill(RadialGradient(colors: [.white.opacity(dark ? 0.12 : 0.5), .clear],
                                          center: glint, startRadius: 0, endRadius: 240))
            }
            .overlay {
                shape.fill(Color.accentColor).opacity(isPasting ? 1 : 0)
            }
            .overlay {
                shape.strokeBorder(RadialGradient(colors: [.white.opacity(dark ? 0.55 : 1), .white.opacity(dark ? 0.08 : 0.45)],
                                                  center: glint, startRadius: 0, endRadius: 320),
                                   lineWidth: 1)
            }
            .shadow(color: .black.opacity(dark ? 0.3 : 0.08), radius: 7, y: 2.5)
            .frame(height: max(0, height))
            .scaleEffect(x: 1 - stretch * 0.045, y: 1)
            .animation(.easeOut(duration: 0.12), value: isPasting)
    }
}
