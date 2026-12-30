import SwiftUI

// Three effects of light: the eclipse of a theme switch, neon on dark glass, and a lamp under the pointer.

private func eased(_ a: CGFloat, _ b: CGFloat, _ x: CGFloat) -> CGFloat { let t = min(max((x - a) / (b - a), 0), 1); return t * t * (3 - 2 * t) }

// MARK: - Eclipse

/// A black disc in a ring of glowing metal. The last point of sun flares at the upper right, then the light comes round
/// from the other side and thickens into the moon.
struct EclipseRing: View {
    /// 0 sun, 1 moon.
    var phase: CGFloat
    var radius: CGFloat = 9.5
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let on = min(eased(0.1, 0.28, phase), 1 - eased(0.74, 0.92, phase))
        let metal = scheme == .dark ? SIMD3(1, 0.85, 0.63) : SIMD3(0.85, 0.57, 0.18)
        // 1 is the metal itself, 2 white, 0.4 its dark side.
        let tone = { (k: Double, a: Double) -> Color in
            let c = k > 1 ? metal + (SIMD3(1, 1, 1) - metal) * (k - 1) : metal * k
            return Color(red: c.x, green: c.y, blue: c.z, opacity: a)
        }
        Canvas { g, size in
            guard on > 0 else { return }
            g.opacity = on
            g.translateBy(x: size.width / 2, y: size.height / 2)
            let r = radius * (0.86 + 0.14 * on), all = CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height)
            let disc = Path(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r)), black = Color(red: 0.024, green: 0.016, blue: 0.012)
            g.fill(Path(all), with: .radialGradient(Gradient(stops: [.init(color: tone(1.1, 0), location: 0), .init(color: tone(1.1, 0.85), location: 0.01), .init(color: tone(1, 0.34), location: 0.3), .init(color: tone(1, 0), location: 1)]),
                                                    center: .zero, startRadius: r * 0.9, endRadius: r * 1.95))
            g.fill(disc, with: .color(black))
            let open = eased(0.5, 0.8, phase)
            if open > 0 {
                g.drawLayer { moon in
                    moon.clip(to: disc)
                    moon.fill(disc, with: .color(tone(1.85, 1)))
                    let shade = r * (1 - 0.04 * open), at = r * 0.62 * open
                    moon.addFilter(.shadow(color: black, radius: 1))
                    moon.fill(Path(ellipseIn: CGRect(x: at - shade, y: -at - shade, width: 2 * shade, height: 2 * shade)), with: .color(black))
                }
            }
            // Metal is light and dark bands, turning as it travels.
            let bands: [(Double, Double)] = [(0, 1.95), (0.1, 1.2), (0.24, 0.5), (0.38, 1.1), (0.5, 1.75), (0.62, 1.05), (0.78, 0.42), (0.9, 1.2), (1, 1.95)]
            g.stroke(disc, with: .conicGradient(Gradient(stops: bands.map { .init(color: tone($0.1, 1), location: $0.0) }), center: .zero, angle: .radians(-0.9 + 2.2 * phase)),
                     lineWidth: max(radius * 0.22, 1.2))
            let spark = exp(-pow((phase - 0.42) / 0.13, 2)), at = CGPoint(x: r * 0.707, y: -r * 0.707), wide = radius * 1.05
            g.blendMode = .plusLighter
            g.fill(Path(ellipseIn: CGRect(x: at.x - wide, y: at.y - wide, width: 2 * wide, height: 2 * wide)),
                   with: .radialGradient(Gradient(stops: [.init(color: .white.opacity(spark), location: 0), .init(color: tone(1.8, 0.75 * spark), location: 0.18), .init(color: tone(1, 0), location: 1)]),
                                         center: at, startRadius: 0, endRadius: wide))
        }
        .frame(width: 60, height: 60)
        .allowsHitTesting(false)
    }
}

// MARK: - Neon

/// A lit tube: a bright line in its own glow.
struct NeonLine<Line: Shape>: View {
    var line: Line
    var color: Color
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let core = scheme == .dark ? color.mix(with: .white, share: 0.75) : color.mix(with: .black, share: 0.25)
        ZStack {
            line.stroke(color, lineWidth: 5).blur(radius: 9).opacity(0.75)
            line.stroke(color, lineWidth: 3.5).blur(radius: 3)
            line.stroke(color, lineWidth: 2.4).opacity(0.8)
            line.stroke(core, lineWidth: 1.3)
        }
        .allowsHitTesting(false)
    }
}

/// A capsule whose upper edge swells around `mid`.
struct NeonWave: Shape {
    var mid: CGFloat
    var rise: CGFloat
    var reach: CGFloat

    static func bell(_ distance: CGFloat, _ reach: CGFloat) -> CGFloat { (1 + cos(.pi * min(abs(distance) / reach, 1))) / 2 }

    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2, w = rect.width
        var points: [CGPoint] = []
        // `up` is 0 where the end caps turn downwards, so the line never breaks.
        func put(_ x: CGFloat, _ y: CGFloat, _ up: CGFloat) { points.append(CGPoint(x: rect.minX + x, y: rect.minY + y - rise * Self.bell(x - mid, reach) * up)) }
        for i in 0...12 { let a = CGFloat.pi / 2 * CGFloat(i) / 12; put(r - r * cos(a), r - r * sin(a), sin(a)) }
        for x in stride(from: r + 3, to: w - r, by: 3) { put(x, 0, 1) }
        for i in (0...12).reversed() { let a = CGFloat.pi / 2 * CGFloat(i) / 12; put(w - r + r * cos(a), r - r * sin(a), sin(a)) }
        var path = Path()
        path.addLines(points)
        path.addArc(center: CGPoint(x: rect.maxX - r, y: rect.minY + r), radius: r, startAngle: .zero, endAngle: .degrees(90), clockwise: false)
        path.addArc(center: CGPoint(x: rect.minX + r, y: rect.minY + r), radius: r, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        path.closeSubpath()
        return path
    }
}

private extension Color {
    /// `mix(with:by:)` needs iOS 18 and macOS 15.
    func mix(with other: Color, share: Double) -> Color {
        let a = resolve(in: EnvironmentValues()), b = other.resolve(in: EnvironmentValues()), t = Float(share)
        return Color(Color.Resolved(red: a.red + (b.red - a.red) * t, green: a.green + (b.green - a.green) * t, blue: a.blue + (b.blue - a.blue) * t))
    }
}

// MARK: - Lamp

extension View {
    /// Glass that reacts to the pointer as if it carried a lamp: light pools under it, catches the nearest edge and leaves
    /// through the far one. The glass stays clear. Put it on a crystal button or on a `crystalPane`, after the glass.
    ///
    /// Follows the pointer on the Mac and iPad, and the finger while it is down on a touch screen.
    public func crystalLamp(radius: CGFloat? = nil, color: Color = Color(red: 1, green: 0.95, blue: 0.88)) -> some View {
        modifier(CrystalLamp(radius: radius, color: color))
    }
}

private struct CrystalLamp: ViewModifier {
    var radius: CGFloat?
    var color: Color
    @State private var at = CGPoint.zero
    @State private var isOn = false
    @Environment(\.crystalStage) private var staged
    @Environment(\.crystalLampPose) private var pose
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.accessibilityReduceTransparency) private var solid

    func body(content: Content) -> some View {
        content
            // On a stage the glass lies behind everything, so the pool fits between it and the label.
            .background { if staged { light(pool: true, edge: false) } }
            .overlay { light(pool: !staged, edge: true) }
            .onContinuousHover { phase in
                switch phase {
                case .active(let point): move(to: point)
                case .ended: isOn = false
                }
            }
            #if os(iOS)
            .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { move(to: $0.location) }.onEnded { _ in isOn = false })
            #endif
    }

    private func move(to point: CGPoint) {
        // A lamp that was out comes on where the pointer is.
        if !isOn { var now = Transaction(); now.disablesAnimations = true; withTransaction(now) { at = point } }
        at = point; isOn = isEnabled && !solid
    }

    private func light(pool: Bool, edge: Bool) -> some View {
        GeometryReader { proxy in
            let size = proxy.size, shape = RoundedRectangle(cornerRadius: radius ?? 1000, style: .circular)
            let goal = pose.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) } ?? at
            Moving(goal.x) { x in
                Moving(goal.y) { y in
                    ZStack {
                        if pool {
                            RadialGradient(colors: [color.opacity(0.42), color.opacity(0)], center: .init(x: x / max(size.width, 1), y: y / max(size.height, 1)), startRadius: 0, endRadius: 75).clipShape(shape)
                        }
                        if edge {
                            shape.strokeBorder(glint(x, y, 95, size), lineWidth: 1.5)
                            shape.strokeBorder(glint(size.width - x, size.height - y, 60, size), lineWidth: 1.5)
                        }
                    }
                }
            }
            .animation(still || !isOn ? nil : .spring(response: 0.2, dampingFraction: 1), value: at)
            .opacity(isOn || pose != nil ? 1 : 0)
            .animation(.easeOut(duration: 0.25), value: isOn)
        }
        .allowsHitTesting(false)
    }

    private func glint(_ x: CGFloat, _ y: CGFloat, _ reach: CGFloat, _ size: CGSize) -> RadialGradient {
        RadialGradient(colors: [color, color.opacity(0)], center: .init(x: x / max(size.width, 1), y: y / max(size.height, 1)), startRadius: 0, endRadius: reach)
    }
}

extension EnvironmentValues {
    /// Holds every lamp at this share of its view's width and height. For previews and screenshots.
    @Entry public var crystalLampPose: CGPoint?
    /// Holds every lens this far between its first stop (0) and its last (1). For previews and screenshots.
    @Entry public var crystalPose: Double?
}
