import AppKit
import SwiftUI

enum Metrics {
    static let width: CGFloat = 560
    static let radius: CGFloat = 26
    /// Abstand der Liste zum Rand. Zeilenradius = Panelradius − Abstand, damit die Ecken konzentrisch laufen.
    static let inset: CGFloat = 8
    static let rowRadius: CGFloat = radius - inset
    static let rowHeight: CGFloat = 54
    static let rowSpacing: CGFloat = 2
    static let listPadding: CGFloat = 2
    static let headerHeight: CGFloat = 52
    static let footerHeight: CGFloat = 40
    static let bannerHeight: CGFloat = 52
    static let emptyHeight: CGFloat = 160
    /// Platz um das Panel für Schatten und Federanimation.
    static let margin: CGFloat = 60

    static var rowStep: CGFloat { rowHeight + rowSpacing }

    static func rowTop(_ index: Int) -> CGFloat {
        listPadding + CGFloat(index) * rowStep
    }

    static func listHeight(rows: Int) -> CGFloat {
        rows <= 0 ? 0 : CGFloat(rows) * rowStep - rowSpacing + 2 * listPadding
    }

    static func chromeHeight(banner: Bool) -> CGFloat {
        headerHeight + (banner ? bannerHeight : 0) + footerHeight
    }
}

/// Für Standbilder ohne Bildschirmaufnahme: Glas wird dann nur angenähert.
private struct SnapshotKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var isSnapshot: Bool {
        get { self[SnapshotKey.self] }
        set { self[SnapshotKey.self] = newValue }
    }
}

/// Liquid Glass ab macOS 26, davor das klassische Milchglas.
struct GlassSurface: ViewModifier {
    let cornerRadius: CGFloat

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isSnapshot) private var isSnapshot

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let dark = colorScheme == .dark
        Group {
            if isSnapshot {
                content
                    .background(shape.fill(dark ? Color(white: 0.17, opacity: 0.84) : Color(white: 0.97, opacity: 0.8)))
                    .clipShape(shape)
                    .overlay(shape.strokeBorder(.white.opacity(dark ? 0.14 : 0.7), lineWidth: 1))
            } else if #available(macOS 26.0, *) {
                content
                    .clipShape(shape)
                    .glassEffect(.regular, in: shape)
            } else {
                content
                    .background(VisualEffect())
                    .clipShape(shape)
                    .overlay(shape.strokeBorder(.white.opacity(dark ? 0.1 : 0.5), lineWidth: 0.5))
            }
        }
        .background(OuterShadow(shape: shape, strength: dark ? 0.34 : 0.14))
    }
}

/// Schatten nur außerhalb der Fläche, damit er das Glas nicht eintrübt.
private struct OuterShadow: View {
    let shape: RoundedRectangle
    let strength: Double

    var body: some View {
        shape
            .fill(.black)
            .shadow(color: .black.opacity(strength), radius: 26, y: 14)
            .mask {
                Rectangle()
                    .padding(-Metrics.margin)
                    .overlay(shape.blendMode(.destinationOut))
                    .compositingGroup()
            }
            .allowsHitTesting(false)
    }
}

private struct VisualEffect: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}
