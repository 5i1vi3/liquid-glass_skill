import SwiftUI

/// The material. Every value has a visible job; change one at a time.
public struct Crystal: Equatable, Sendable {
    /// Width of the curved shoulder, in points. Capped at the shape's half height.
    public var bevel = 16.0
    /// How strongly the shoulder bends the page, relative to `bevel`.
    public var depth = 1.0
    public var ior = 1.5
    /// 0 is colourless, 1 is a prism. Shows only where the page has contrast.
    public var dispersion = 0.45
    /// Magnification at the centre.
    public var zoom = 1.0
    /// Blur in points. Leave at 0 for clear glass.
    public var frost = 0.0
    /// White lift that separates the glass from the page.
    public var lift = 0.05
    public var rim = 0.9
    public var shadow = 0.6

    public init() {}

    public func with(_ change: (inout Crystal) -> Void) -> Crystal { var c = self; change(&c); return c }

    /// Panels, cards, buttons.
    public static let clear = Crystal()
    /// A knob or selection while it is held: one thick lens.
    public static let lens = Crystal().with { $0.bevel = 100; $0.depth = 0.95; $0.zoom = 1.18; $0.dispersion = 1; $0.lift = 0.10; $0.rim = 0.7; $0.shadow = 0.7 }
    /// One hero element per screen.
    public static let prism = Crystal().with { $0.bevel = 24; $0.depth = 1.5; $0.dispersion = 1; $0.rim = 1.1 }
    /// Flat: no optics. A held lens morphs out of this.
    public static let flat = Crystal().with { $0.bevel = 100; $0.depth = 0; $0.dispersion = 0; $0.lift = 0; $0.rim = 0; $0.shadow = 0.15 }

    /// Every value on the way from `a` (0) to `b` (1).
    public static func mix(_ a: Crystal, _ b: Crystal, _ t: Double) -> Crystal {
        let t = min(max(t, 0), 1)
        var c = b
        for key in [\Crystal.bevel, \.depth, \.ior, \.dispersion, \.zoom, \.frost, \.lift, \.rim, \.shadow] {
            c[keyPath: key] = a[keyPath: key] + (b[keyPath: key] - a[keyPath: key]) * t
        }
        return c
    }
}

/// One piece of glass, placed in the coordinates of the view that is being bent.
public struct CrystalLens: Equatable {
    public var rect: CGRect
    /// `nil` is a capsule.
    public var radius: CGFloat?
    public var material: Crystal
    public var tint: Color = .clear
    /// Recolours solid glyphs seen through the lens.
    public var ink: Color = .clear
    /// The white flash of a press, 0...1.
    public var glow = 0.0
    /// Position of a passing streak of light, 0...1.
    public var sheen = 0.0
    public var opacity = 1.0

    public init(_ rect: CGRect, radius: CGFloat? = nil, material: Crystal = .clear) {
        self.rect = rect; self.radius = radius; self.material = material
    }

    // The order must match the enum in Crystal.metal.
    func packed(in env: EnvironmentValues, offset: CGFloat) -> [Double] {
        let t = tint.resolve(in: env), i = ink.resolve(in: env), m = material
        return [rect.minX + offset, rect.minY + offset, rect.width, rect.height, radius ?? min(rect.width, rect.height) / 2,
                m.bevel, m.depth, m.ior, m.dispersion, m.zoom, m.frost, m.lift,
                Double(t.red), Double(t.green), Double(t.blue), Double(t.opacity),
                Double(i.red), Double(i.green), Double(i.blue), Double(i.opacity),
                glow, m.rim, m.shadow, sheen, opacity]
    }
}

extension EnvironmentValues {
    /// Unit vector from the glass towards the light. Shared, so every edge on screen agrees.
    @Entry public var crystalLight = CGVector(dx: -0.6, dy: -0.8)
    @Entry var crystalStage = false
}

extension View {
    /// Bends this view through the given lenses. `bleed` is room for lenses and shadows that leave its bounds.
    ///
    /// Only this view's own drawing is bent. Views backed by UIKit or AppKit (text fields, lists, web views, video,
    /// system glass) can't be drawn into a shader: keep them above the glass, never inside.
    public func crystal(_ lenses: [CrystalLens], merge: Double = 0, bleed: CGFloat = 24) -> some View {
        modifier(CrystalEffect(lenses: lenses, merge: merge, bleed: bleed))
    }
}

struct CrystalEffect: ViewModifier {
    var lenses: [CrystalLens]
    var merge: Double
    var bleed: CGFloat
    @Environment(\.self) private var env

    func body(content: Content) -> some View {
        let solid = env.accessibilityReduceTransparency
        let pieces = lenses.map { lens in
            guard solid else { return lens }
            var l = lens
            l.material.frost = max(l.material.frost, 14); l.material.dispersion = 0; l.material.lift = max(l.material.lift, 0.35)
            return l
        }
        content
            .padding(bleed)
            // The shader only runs where something is drawn, so lay down one invisible step of colour.
            .background(Color.black.opacity(0.004))
            .modifier(CrystalPass(values: Numbers(pieces.flatMap { $0.packed(in: env, offset: bleed) }), merge: merge,
                                  light: env.crystalLight, contrast: env.colorSchemeContrast == .increased ? 1 : 0))
            .padding(-bleed)
    }
}

/// Shader arguments don't animate by themselves. This does it for all of them.
private struct CrystalPass: ViewModifier, Animatable {
    var values: Numbers
    var merge: Double
    var light: CGVector
    var contrast: Double
    nonisolated var animatableData: Numbers {
        get { values }
        set { values = newValue }
    }

    func body(content: Content) -> some View {
        // Without the group, SwiftUI runs the shader once per subview and the light adds up in visible blocks.
        content.compositingGroup().layerEffect(
            CrystalShaders.library.crystal(
                .boundingRect, .floatArray(values.list.map(Float.init)), .float(merge),
                .float2(light), .float(contrast)),
            maxSampleOffset: CGSize(width: 90, height: 90), isEnabled: !values.list.isEmpty)
    }
}

struct Numbers: VectorArithmetic, Sendable {
    var list: [Double]
    init(_ list: [Double]) { self.list = list }
    static var zero: Numbers { Numbers([]) }
    var magnitudeSquared: Double { list.reduce(0) { $0 + $1 * $1 } }
    mutating func scale(by rhs: Double) { for i in list.indices { list[i] *= rhs } }
    static func + (a: Numbers, b: Numbers) -> Numbers { zip(a, b, +) }
    static func - (a: Numbers, b: Numbers) -> Numbers { zip(a, b, -) }
    private static func zip(_ a: Numbers, _ b: Numbers, _ op: (Double, Double) -> Double) -> Numbers {
        Numbers((0..<max(a.list.count, b.list.count)).map { op($0 < a.list.count ? a.list[$0] : 0, $0 < b.list.count ? b.list[$0] : 0) })
    }
}

enum CrystalShaders {
    #if SWIFT_PACKAGE
    static let library = ShaderLibrary.bundle(.module)
    #else
    static let library = ShaderLibrary.default
    #endif
}

// MARK: - Motion

public enum CrystalMotion {
    /// The side of a lens that leads, and the side that follows. The gap between them is the stretch.
    public static let lead = Animation.spring(response: 0.26, dampingFraction: 0.78)
    public static let trail = Animation.spring(response: 0.40, dampingFraction: 0.76)
    public static let press = Animation.spring(response: 0.30, dampingFraction: 0.62)
    public static let release = Animation.spring(response: 0.42, dampingFraction: 0.74)
    /// Holds white for a moment, then clears.
    public static let flash = Animation.easeIn(duration: 0.5)
    /// `lead` and `trail` for a lens that shows something on its way, such as an eclipse.
    public static let slowLead = Animation.spring(response: 0.62, dampingFraction: 0.9)
    public static let slowTrail = Animation.spring(response: 0.74, dampingFraction: 0.9)
    /// Under Reduce Motion: no stretch, no overshoot.
    public static let calm = Animation.easeInOut(duration: 0.2)

    /// How much a lens thins as it is pulled longer than its resting width.
    static func squash(stretch: CGFloat) -> CGFloat {
        // TODO(human): choose how the glass feels. Return the height factor for `stretch` (0 at rest, 1 when twice as long).
        1 - 0.22 * min(max(stretch, 0), 1)
    }
}

/// Hands its content a value that moves with its own spring.
struct Moving<Content: View>: View, Animatable {
    var value: CGFloat
    @ViewBuilder var content: (CGFloat) -> Content
    init(_ value: CGFloat, @ViewBuilder content: @escaping (CGFloat) -> Content) { self.value = value; self.content = content }
    nonisolated var animatableData: CGFloat {
        get { value }
        set { value = newValue }
    }
    var body: some View { content(value) }
}

/// A lens that travels along x. Its leading edge arrives first and the trailing edge catches up, so it stretches like a drop.
struct CrystalGlide<Content: View>: View {
    var center: CGFloat
    var width: CGFloat
    /// -1 or 1: the way it is travelling.
    var heading: CGFloat
    var press: CGFloat
    var isSlow = false
    /// Horizontal span, height factor and press amount, all in motion.
    @ViewBuilder var content: (ClosedRange<CGFloat>, CGFloat, CGFloat) -> Content
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let left = center - width / 2, right = center + width / 2
        let slow = still ? CrystalMotion.calm : isSlow ? CrystalMotion.slowTrail : CrystalMotion.trail
        let fast = still ? CrystalMotion.calm : isSlow ? CrystalMotion.slowLead : CrystalMotion.lead
        Moving(left) { l in
            Moving(right) { r in
                Moving(press) { p in
                    let hi = max(r, l + 1)
                    content(l...hi, CrystalMotion.squash(stretch: (hi - l) / max(width, 1) - 1), p)
                }
                .animation(still ? CrystalMotion.calm : (press > 0 ? CrystalMotion.press : CrystalMotion.release), value: press)
            }
            .animation(heading > 0 ? fast : slow, value: right)
        }
        .animation(heading > 0 ? slow : fast, value: left)
    }
}
