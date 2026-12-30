import SwiftUI

/// A slider whose solid knob becomes a clear lens while it is held, so the value shows through it.
public struct CrystalSlider: View {
    @Binding private var value: Double
    private let range: ClosedRange<Double>
    private let title: LocalizedStringKey
    @State private var isHeld = false
    @State private var grab: Double?
    @State private var heading: CGFloat = 1
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.crystalHeld) private var pinned

    public init(_ title: LocalizedStringKey, value: Binding<Double>, in range: ClosedRange<Double> = 0...1) {
        self.title = title; _value = value; self.range = range
    }

    public var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width, height = proxy.size.height, inset: CGFloat = 19, run = max(width - inset * 2, 1)
            let part = (min(max(value, range.lowerBound), range.upperBound) - range.lowerBound) / (range.upperBound - range.lowerBound)
            let on = isHeld || pinned
            CrystalGlide(center: inset + run * part, width: on ? 60 : 38, heading: heading, press: on ? 1 : 0) { span, squash, p in
                let mid = (span.lowerBound + span.upperBound) / 2, tall = (24 + 16 * p) * squash
                ZStack(alignment: .leading) {
                    Capsule().fill(.gray.opacity(0.38)).frame(height: 7)
                    Capsule().fill(.tint).frame(width: max(mid, 7), height: 7)
                }
                .frame(width: width, height: height)
                .crystal([lens(CGRect(x: span.lowerBound, y: (height - tall) / 2, width: span.upperBound - span.lowerBound, height: tall), p)], bleed: 30)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { touch in
                    isHeld = true
                    let start = grab ?? (abs(touch.startLocation.x - inset - run * part) < 34 ? part : (touch.startLocation.x - inset) / run)
                    grab = start
                    let next = min(max(start + touch.translation.width / run, 0), 1)
                    if abs(next - part) > 0.001 { heading = next > part ? 1 : -1 }
                    value = range.lowerBound + next * (range.upperBound - range.lowerBound)
                }
                .onEnded { _ in isHeld = false; grab = nil })
        }
        .frame(height: 44)
        .opacity(isEnabled ? 1 : 0.4)
        .sensoryFeedback(.impact(weight: .light), trigger: value == range.lowerBound || value == range.upperBound) { _, end in end }
        .accessibilityRepresentation { Slider(value: $value, in: range) { Text(title) } }
    }

    private func lens(_ rect: CGRect, _ press: CGFloat) -> CrystalLens {
        var lens = CrystalLens(rect, material: .mix(.flat, .lens.with { $0.zoom = 1.5; $0.lift = 0.12 }, press))
        lens.tint = .white.opacity(1 - min(max(press, 0), 1))
        return lens
    }
}
