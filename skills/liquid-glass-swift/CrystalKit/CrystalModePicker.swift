import SwiftUI

/// The mode slider that iOS 27 beta 4 added for AirPods in Control Center. At rest the choice sits on a solid pill.
/// Touch it and the pill flashes, swells past the track and turns clear, bending the track's edge into colour.
public struct CrystalModePicker<Value: Hashable>: View {
    public struct Mode {
        var value: Value, title: String, symbol: String
        public init(_ value: Value, _ title: String, symbol: String) { self.value = value; self.title = title; self.symbol = symbol }
    }
    @Binding private var selection: Value
    private let title: LocalizedStringKey
    private let modes: [Mode]
    private let tint: Color
    private let height: CGFloat = 52

    public init(_ title: LocalizedStringKey, selection: Binding<Value>, modes: [Mode], tint: Color = .accentColor) {
        self.tint = tint; self.title = title; _selection = selection; self.modes = modes
    }

    public var body: some View {
        VStack(spacing: 10) {
            GeometryReader { proxy in
                let stops = stops(proxy.size.width)
                CrystalSelector(selection: index, stops: stops, size: CGSize(width: proxy.size.width, height: height),
                                restSize: CGSize(width: height * 1.2, height: height * 0.88), heldSize: CGSize(width: height * 1.52, height: height * 1.14),
                                held: .lens.with { $0.lift = 0.20 }, restTint: tint) { mid, width in
                    ZStack {
                        CrystalTrack()
                        ForEach(modes.indices, id: \.self) { i in
                            Image(systemName: modes[i].symbol).font(.system(size: 19, weight: .semibold))
                                .position(x: stops[i], y: height / 2)
                                // Clears the way as the lens closes in, and shows small at its edge as it leaves.
                                .opacity(min(max((abs(stops[i] - mid) - width * 0.30) / (width * 0.25), 0), 1))
                        }
                    }
                    .foregroundStyle(.primary)
                } carried: { i, _, press in
                    if modes.indices.contains(i) {
                        Image(systemName: modes[i].symbol).font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(.primary)
                            // White on the solid pill, the label colour once the pill is clear.
                            .overlay { Image(systemName: modes[i].symbol).font(.system(size: 19, weight: .semibold)).foregroundStyle(.white).opacity(1 - press) }
                            .scaleEffect(1.05 + 0.25 * press)
                    }
                }
            }
            .frame(height: height)
            GeometryReader { proxy in
                let stops = stops(proxy.size.width)
                ForEach(modes.indices, id: \.self) { i in
                    Text(modes[i].title).font(.caption.weight(.semibold)).fixedSize().position(x: stops[i], y: 8)
                }
            }
            .frame(height: 16)
        }
        .accessibilityRepresentation {
            Picker(title, selection: $selection) { ForEach(modes, id: \.value) { Text($0.title).tag($0.value) } }
        }
    }

    private var index: Binding<Int> {
        Binding { modes.firstIndex { $0.value == selection } ?? 0 } set: { selection = modes[$0].value }
    }

    private func stops(_ width: CGFloat) -> [CGFloat] {
        let inset = height * 0.65, gap = (width - inset * 2) / CGFloat(max(modes.count - 1, 1))
        return modes.indices.map { inset + gap * CGFloat($0) }
    }
}
