import SwiftUI

/// Glass that arrives like a drop: a sliver, then a bead, then the full pane, with its label coming into focus last.
/// Needs a `CrystalStage`. Lay it out at its full size; only the drawing changes.
public struct CrystalReveal<Content: View>: View {
    private let isShown: Bool
    private let radius: CGFloat?
    private let material: Crystal
    private let content: Content
    @State private var step = 0
    @Environment(\.accessibilityReduceMotion) private var still

    public init(isShown: Bool, radius: CGFloat? = nil, material: Crystal = .clear, @ViewBuilder content: () -> Content) {
        self.isShown = isShown; self.radius = radius; self.material = material; self.content = content()
    }

    public var body: some View {
        content
            .opacity(step == 3 ? 1 : 0).blur(radius: step == 3 || still ? 0 : 10).scaleEffect(step == 3 || still ? 1 : 0.9)
            .background {
                GeometryReader { proxy in
                    let full = proxy.size, bead = min(full.width, full.height, 72)
                    let size = [CGSize(width: bead * 0.5, height: 3), CGSize(width: bead, height: 8), CGSize(width: bead, height: bead), full][still ? 3 : step]
                    Color.clear
                        .frame(width: size.width, height: size.height)
                        .crystalPane(material, radius: radius.map { min($0, size.height / 2) }, opacity: step == 0 ? 0 : 1)
                        .position(x: full.width / 2, y: full.height / 2)
                }
            }
            .allowsHitTesting(isShown)
            .accessibilityHidden(!isShown)
            .task(id: isShown) { await play() }
    }

    private func play() async {
        if still { return withAnimation(CrystalMotion.calm) { step = isShown ? 3 : 0 } }
        let steps: [(Int, Animation, Int)] = isShown
            ? [(1, .easeOut(duration: 0.12), 90), (2, .spring(response: 0.26, dampingFraction: 0.62), 210), (3, .spring(response: 0.46, dampingFraction: 0.70), 0)]
            : [(2, .spring(response: 0.30, dampingFraction: 0.85), 170), (0, .easeIn(duration: 0.16), 0)]
        if !isShown && step == 0 { return }
        for (next, animation, wait) in steps {
            withAnimation(animation) { step = next }
            if wait > 0 { try? await Task.sleep(for: .milliseconds(wait)) }
            if Task.isCancelled { return }
        }
    }
}

extension View {
    /// Splits a logo, symbol or number into its spectrum. Animate `amount` from 1 to 0 to bring it into focus.
    public func crystalPrism(_ amount: Double, angle: Angle = .degrees(-20), reach: CGFloat = 14) -> some View {
        modifier(PrismEffect(amount: amount, angle: angle, reach: reach))
    }
}

private struct PrismEffect: ViewModifier, Animatable {
    var amount: Double
    var angle: Angle
    var reach: CGFloat
    nonisolated var animatableData: Double {
        get { amount }
        set { amount = newValue }
    }
    func body(content: Content) -> some View {
        content.padding(reach * 2).background(Color.black.opacity(0.004)).compositingGroup().layerEffect(
            CrystalShaders.library.crystalPrism(.boundingRect, .float2(cos(angle.radians) * reach * amount, sin(angle.radians) * reach * amount),
                                                .float(reach * 1.5 * amount)),
            maxSampleOffset: CGSize(width: reach * 4, height: reach * 4), isEnabled: abs(amount) > 0.002)
        .padding(-reach * 2)
    }
}

/// A glass sphere with a moving band of split light, for assistants, recording and voice.
/// Feed `level` (0...1) from the audio, smoothed.
public struct CrystalOrb: View {
    private let level: Double
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var start = Date()

    public init(level: Double) { self.level = level }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: still)) { timeline in
            OrbPass(time: still ? 0.6 : timeline.date.timeIntervalSince(start), level: min(max(level, 0), 1))
        }
        .aspectRatio(1, contentMode: .fit)
        .animation(.easeOut(duration: 0.18), value: level)
        .accessibilityHidden(true)
    }

    private struct OrbPass: View, Animatable {
        var time: Double
        var level: Double
        nonisolated var animatableData: Double {
            get { level }
            set { level = newValue }
        }
        var body: some View {
            Rectangle().fill(.white).colorEffect(CrystalShaders.library.crystalOrb(.boundingRect, .float(time), .float(level)))
        }
    }
}
