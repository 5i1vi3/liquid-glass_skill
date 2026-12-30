import SwiftUI

/// The shared behaviour behind the toggle, mode picker and tab bar: one lens over a row of slots.
/// At rest it is `rest` + `restTint`. While held it swells into `held`, follows the finger, then settles on a slot.
struct CrystalSelector<Base: View, Carried: View>: View {
    @Binding var selection: Int
    /// Where the lens stops, along x.
    var stops: [CGFloat]
    var size: CGSize
    var restSize: CGSize
    var heldSize: CGSize
    var rest: Crystal = .flat
    var held: Crystal = .lens
    var restTint: Color = .clear
    var ink: Color = .clear
    var flashes = true
    /// Night glow: a lit tube around the lens, or, with `isWave`, the bar's whole outline, swelling over the lens.
    var neon: Color?
    var isWave = false
    /// Takes its time after a tap. A drag still follows the finger closely.
    var isSlow = false
    /// Drawn under the lens and bent by it. Gets the lens centre and width.
    @ViewBuilder var base: (CGFloat, CGFloat) -> Base
    /// Rides on top of the lens, never bent. Gets the nearest slot, the lens centre and the press amount.
    @ViewBuilder var carried: (Int, CGFloat, CGFloat) -> Carried

    @State private var finger: CGFloat?
    @State private var isHeld = false
    @State private var isDragged = false
    @State private var heading: CGFloat = 1
    @State private var glow = 0.0
    @State private var letGo: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.crystalHeld) private var pinned
    @Environment(\.crystalPose) private var pose

    private func nearest(_ x: CGFloat) -> Int {
        stops.indices.min { abs(stops[$0] - x) < abs(stops[$1] - x) } ?? 0
    }

    var body: some View {
        let on = isHeld || pinned
        let center = pose.map { stops[0] + ((stops.last ?? 0) - stops[0]) * $0 } ?? finger ?? (stops.indices.contains(selection) ? stops[selection] : 0)
        CrystalGlide(center: center, width: on ? heldSize.width : restSize.width, heading: heading, press: on ? 1 : 0, isSlow: isSlow && !isDragged) { span, squash, p in
            let height = (restSize.height + (heldSize.height - restSize.height) * p) * squash
            let mid = (span.lowerBound + span.upperBound) / 2, width = span.upperBound - span.lowerBound
            base(mid, width)
                .frame(width: size.width, height: size.height)
                .crystal([lens(CGRect(x: span.lowerBound, y: (size.height - height) / 2, width: width, height: height), p)], bleed: 40)
                .overlay { if let neon { glow(neon, mid, width, height) } }
                .overlay { carried(nearest(mid), mid, p).position(x: mid, y: size.height / 2) }
        }
        .frame(width: size.width, height: size.height)
        .opacity(isEnabled ? 1 : 0.4)
        .contentShape(Capsule())
        .gesture(drag)
        .sensoryFeedback(.selection, trigger: nearest(center))
    }

    @ViewBuilder private func glow(_ color: Color, _ mid: CGFloat, _ width: CGFloat, _ height: CGFloat) -> some View {
        if isWave {
            NeonLine(line: NeonWave(mid: mid, rise: Self.rise(size, width / restSize.width), reach: Self.reach(restSize)), color: color)
        } else {
            NeonLine(line: Capsule(), color: color).frame(width: width, height: height).position(x: mid, y: size.height / 2)
        }
    }
    /// The wave is lower while it runs.
    static func rise(_ size: CGSize, _ stretch: CGFloat) -> CGFloat { min(size.height * 0.3, 17) * (1 - 0.55 * min(max((stretch - 1) * 1.6, 0), 1)) }
    static func reach(_ lens: CGSize) -> CGFloat { min(max(lens.width * 0.72, 26), 64) }

    private func lens(_ rect: CGRect, _ press: CGFloat) -> CrystalLens {
        var lens = CrystalLens(rect, material: .mix(rest, held, press))
        lens.tint = restTint.opacity(1 - min(max(press, 0), 1))
        lens.ink = ink
        lens.glow = glow
        return lens
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { touch in
                letGo?.cancel()
                let x = min(max(touch.location.x, stops.first ?? 0), stops.last ?? 0)
                let from = finger ?? stops[selection]
                if abs(x - from) > 0.5 { heading = x > from ? 1 : -1 }
                isDragged = abs(touch.translation.width) > 3 || (isDragged && isHeld)
                // A touch on the lens picks it up where it is. It follows once the finger moves.
                if finger != nil || abs(touch.translation.width) > 3 || nearest(x) != selection { finger = x }
                if !isHeld {
                    isHeld = true
                    if flashes && !still {
                        glow = 0.95
                        withAnimation(CrystalMotion.flash) { glow = 0 }
                    }
                }
            }
            .onEnded { touch in
                let from = finger ?? stops[selection]
                let tapped = abs(touch.translation.width) < 4
                let target = nearest(tapped ? touch.location.x : (touch.location.x + touch.predictedEndLocation.x) / 2)
                heading = stops[target] >= from ? 1 : -1
                selection = target
                finger = nil
                // Stay glass until the lens has arrived. Turning solid in flight looks like a mistake.
                letGo = Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(tapped ? (isSlow ? 520 : 240) : 140))
                    if !Task.isCancelled { isHeld = false }
                }
            }
    }
}

extension EnvironmentValues {
    /// Keeps every lens in its held state. For previews and screenshots.
    @Entry public var crystalHeld = false
}

/// A clear track with a lit edge. It is drawn, not system glass, so that a lens can bend its edge.
struct CrystalTrack: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Capsule()
            .fill(LinearGradient(colors: scheme == .dark ? [.white.opacity(0.20), .white.opacity(0.13)] : [.white.opacity(0.42), .white.opacity(0.30)],
                                 startPoint: .top, endPoint: .bottom))
            .overlay {
                Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.75), .white.opacity(0.22), .white.opacity(0.55)],
                                                      startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
            }
    }
}
