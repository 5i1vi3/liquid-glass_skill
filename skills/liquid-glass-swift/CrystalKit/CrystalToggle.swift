import SwiftUI

/// A switch whose knob turns to clear glass while it is held.
///
/// `Toggle` already does this on iOS 26 and macOS 26. Use this for a clearer lens, or for the same look on earlier systems.
public struct CrystalToggle: View {
    @Binding private var isOn: Bool
    private let title: LocalizedStringKey
    private let size = CGSize(width: 64, height: 28)
    private let knob = CGSize(width: 38, height: 24)

    public init(_ title: LocalizedStringKey, isOn: Binding<Bool>) { self.title = title; _isOn = isOn }

    public var body: some View {
        let first = 2 + knob.width / 2, last = size.width - first
        CrystalSelector(selection: Binding { isOn ? 1 : 0 } set: { isOn = $0 == 1 },
                        stops: [first, last], size: size, restSize: knob, heldSize: CGSize(width: 56, height: 38),
                        held: .lens.with { $0.zoom = 1; $0.lift = 0.16 }, restTint: .white, flashes: false) { mid, _ in
            let on = min(max((mid - first) / (last - first), 0), 1)
            ZStack {
                Capsule().fill(Color.gray.opacity(0.42))
                Capsule().fill(.tint).opacity(on)
            }
        } carried: { _, _, _ in EmptyView() }
        .accessibilityRepresentation { Toggle(title, isOn: $isOn) }
    }
}

/// Light and dark. With the ring, by way of an eclipse: the sun's rays draw in, the disc goes dark inside a ring of glowing
/// metal, the moon comes out. Without it, the sun turns into the moon directly.
public struct CrystalThemeToggle: View {
    public enum Style: Sendable { case ring, plain }
    @Binding private var isDark: Bool
    private let style: Style
    private let size = CGSize(width: 116, height: 50)

    public init(isDark: Binding<Bool>, style: Style = .ring) { _isDark = isDark; self.style = style }

    public var body: some View {
        let first: CGFloat = 31, last = size.width - 31
        CrystalSelector(selection: Binding { isDark ? 1 : 0 } set: { isDark = $0 == 1 },
                        stops: [first, last], size: size, restSize: CGSize(width: 54, height: 42), heldSize: CGSize(width: 66, height: 56),
                        rest: .lens.with { $0.depth = 0.5; $0.zoom = 1; $0.lift = 0.02 },
                        held: .lens.with { $0.zoom = 1; $0.lift = 0.04 }, flashes: false, isSlow: style == .ring) { mid, width in
            ZStack {
                CrystalTrack()
                Image(systemName: "sun.max").position(x: first, y: size.height / 2).opacity(away(first, mid, width))
                Image(systemName: "moon").position(x: last, y: size.height / 2).opacity(away(last, mid, width))
            }
            .font(.system(size: 17))
            .foregroundStyle(.primary.opacity(0.7))
        } carried: { _, mid, press in
            Eclipse(phase: min(max((mid - first) / (last - first), 0), 1), ring: style == .ring).scaleEffect(1 + 0.12 * press)
        }
        .accessibilityRepresentation { Toggle("Dark appearance", isOn: $isDark) }
    }

    private func away(_ x: CGFloat, _ mid: CGFloat, _ width: CGFloat) -> Double { min(max((abs(x - mid) - width * 0.35) / 14, 0), 1) }
}

/// Sun to moon. The disc is bitten into a crescent; with the ring, that happens behind the eclipse.
private struct Eclipse: View {
    var phase: CGFloat
    var ring: Bool
    var body: some View {
        let rays = max(0, 1 - phase / 0.38), moon = min(max((phase - 0.62) / 0.38, 0), 1)
        // The plain disc and symbol step aside while the ring is lit.
        let seen = ring ? max(1 - phase / 0.24, moon) : 1, bite = ring ? (phase < 0.5 ? 0 : 1) : min(max((phase - 0.2) / 0.7, 0), 1)
        ZStack {
            ForEach(0..<8) { i in
                Capsule().fill(.primary).frame(width: 1.8, height: 4.5 * rays).offset(y: -11.5 + 2.5 * (1 - rays))
                    .rotationEffect(.degrees(Double(i) * 45 + phase * 60)).opacity(rays)
            }
            Circle().fill(.primary)
                .overlay { Circle().scale(0.92).offset(x: 16 - 11.5 * bite, y: -16 + 11.5 * bite).blendMode(.destinationOut) }
                .compositingGroup()
                .frame(width: 12 + 6 * bite, height: 12 + 6 * bite)
                .opacity(max(seen, 0))
            if ring { EclipseRing(phase: phase) }
        }
        .frame(width: 34, height: 34)
    }
}
