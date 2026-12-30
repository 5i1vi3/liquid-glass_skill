import SwiftUI

/// A tab bar with a lens you can drag. Glyphs grow, bend and take the accent colour only where the lens covers them.
///
/// Reach for `TabView` first: it brings minimising, the search tab, accessories and the iPad sidebar. Use this one when
/// the bar is the app's signature and has two to five fixed tabs.
public struct CrystalTabBar<Value: Hashable>: View {
    public struct Tab {
        var value: Value, title: String, symbol: String
        public init(_ value: Value, _ title: String, symbol: String) { self.value = value; self.title = title; self.symbol = symbol }
    }
    public enum Style: Sendable {
        /// The lens slides under the finger and stretches between tabs.
        case glide
        /// The chosen tab opens to show its name; the others are only symbols.
        case name
        /// A bead of glass pulls away from the bar, hops, and melts back in over the new tab.
        case bead
        /// Night glow: a lit tube around the lens. For dark screens.
        case neon
        /// Night glow: the whole outline is lit and swells over the chosen tab, which rides up with it. For dark screens.
        case wave
    }
    @Binding private var selection: Value
    private let tabs: [Tab]
    private let style: Style
    private let tint: Color
    private let height: CGFloat = 62

    /// A shader can't read `.tint(...)` from the environment, so the colour is passed in.
    public init(selection: Binding<Value>, tabs: [Tab], style: Style = .glide, tint: Color = .accentColor) {
        _selection = selection; self.tabs = tabs; self.style = style; self.tint = tint
    }

    public var body: some View {
        GeometryReader { proxy in
            switch style {
            case .glide: glide(proxy.size.width)
            case .neon: glide(proxy.size.width, neon: true)
            case .wave: wave(proxy.size.width)
            case .name: NameBar(selection: index, tabs: tabs.map { ($0.title, $0.symbol) }, height: 54, tint: tint)
            case .bead: BeadBar(selection: index, symbols: tabs.map(\.symbol), width: proxy.size.width, height: 52, tint: tint)
            }
        }
        .frame(height: height)
        .frame(maxWidth: 420)
        .accessibilityRepresentation {
            HStack {
                ForEach(tabs, id: \.value) { tab in
                    Button(tab.title) { selection = tab.value }.accessibilityAddTraits(tab.value == selection ? .isSelected : [])
                }
            }
        }
    }

    private var index: Binding<Int> {
        Binding { tabs.firstIndex { $0.value == selection } ?? 0 } set: { selection = tabs[$0].value }
    }

    private func glide(_ width: CGFloat, neon: Bool = false) -> some View {
        let cell = (width - 8) / CGFloat(max(tabs.count, 1))
        let stops = tabs.indices.map { 4 + cell * (CGFloat($0) + 0.5) }
        return CrystalSelector(selection: index, stops: stops, size: CGSize(width: width, height: height),
                               restSize: CGSize(width: cell, height: height - 8), heldSize: CGSize(width: max(cell * 1.12, 84), height: height + 12),
                               held: .lens.with { $0.lift = 0.04; $0.zoom = 1.2; $0.depth = 0.7 },
                               restTint: neon ? tint.opacity(0.10) : .primary.opacity(0.10), ink: neon ? .clear : tint, flashes: false, neon: neon ? tint : nil) { _, _ in
            ZStack {
                CrystalTrack()
                ForEach(tabs.indices, id: \.self) { i in label(tabs[i]).position(x: stops[i], y: height / 2) }
            }
            .foregroundStyle(.primary)
        } carried: { _, _, _ in EmptyView() }
    }

    private func label(_ tab: Tab) -> some View {
        VStack(spacing: 3) {
            Image(systemName: tab.symbol).font(.system(size: 20, weight: .medium)).frame(height: 24)
            Text(tab.title).font(.system(size: 10, weight: .semibold)).lineLimit(1)
        }
    }

    private func wave(_ width: CGFloat) -> some View {
        let cell = (width - 8) / CGFloat(max(tabs.count, 1)), size = CGSize(width: width, height: height), rest = CGSize(width: cell, height: height - 8)
        let stops = tabs.indices.map { 4 + cell * (CGFloat($0) + 0.5) }, none = Crystal.flat.with { $0.shadow = 0 }
        // The wave is the selection, so the lens itself shows nothing.
        return CrystalSelector(selection: index, stops: stops, size: size, restSize: rest, heldSize: rest, rest: none, held: none, flashes: false, neon: tint, isWave: true) { mid, wide in
            let rise = CrystalSelector<EmptyView, EmptyView>.rise(size, wide / cell), reach = CrystalSelector<EmptyView, EmptyView>.reach(rest)
            ZStack {
                CrystalTrack().opacity(0.6)
                NeonWave(mid: mid, rise: rise, reach: reach).fill(tint.opacity(0.07))
                ForEach(tabs.indices, id: \.self) { i in
                    label(tabs[i]).position(x: stops[i], y: height / 2 - rise * 0.5 * NeonWave.bell(stops[i] - mid, reach))
                }
            }
            .foregroundStyle(.primary)
        } carried: { _, _, _ in EmptyView() }
    }
}

private struct NameBar: View {
    @Binding var selection: Int
    var tabs: [(title: String, symbol: String)]
    var height: CGFloat
    var tint: Color
    @Environment(\.accessibilityReduceMotion) private var still
    @Namespace private var space

    var body: some View {
        HStack(spacing: 2) {
            ForEach(tabs.indices, id: \.self) { i in
                let on = i == selection
                HStack(spacing: 7) {
                    Image(systemName: tabs[i].symbol).font(.system(size: 18, weight: .medium))
                    if on { Text(tabs[i].title).font(.subheadline.weight(.semibold)).fixedSize().transition(.blurReplace) }
                }
                .foregroundStyle(on ? tint : .primary)
                .padding(.horizontal, on ? 18 : 0)
                .frame(maxWidth: on ? nil : .infinity).frame(height: height - 10)
                .background { if on { Color.clear.matchedGeometryEffect(id: "lens", in: space).anchorPreference(key: LensKey.self, value: .bounds) { $0 } } }
                .contentShape(Rectangle())
                .onTapGesture { withAnimation(still ? CrystalMotion.calm : .spring(response: 0.42, dampingFraction: 0.74)) { selection = i } }
            }
        }
        .padding(5)
        .backgroundPreferenceValue(LensKey.self) { anchor in
            GeometryReader { proxy in
                CrystalTrack().crystal(anchor.map { [CrystalLens(proxy[$0], material: .clear.with { $0.lift = 0.16; $0.shadow = 0.5 })] } ?? [])
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

private struct LensKey: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) { value = value ?? nextValue() }
}

/// The bar and the bead are one liquid: the shader blends their outlines where they come close.
private struct BeadBar: View {
    @Binding var selection: Int
    var symbols: [String]
    var width: CGFloat
    var height: CGFloat
    var tint: Color
    @State private var hop = 0.0
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let cell = width / CGFloat(max(symbols.count, 1)), size: CGFloat = 46
        Moving(cell * (CGFloat(selection) + 0.5)) { x in
            Moving(hop) { lift in
                // Down inside the bar mid-hop, up on its rim at rest.
                let y = -10 + lift * 38
                ZStack {
                    ForEach(symbols.indices, id: \.self) { i in
                        Image(systemName: symbols[i]).font(.system(size: 19, weight: .medium))
                            .position(x: cell * (CGFloat(i) + 0.5), y: height / 2)
                            .opacity(min(max((abs(cell * (CGFloat(i) + 0.5) - x) - 14) / 22, 0), 1))
                    }
                }
                .frame(width: width, height: height)
                .crystal([bar, bead(CGRect(x: x - size / 2, y: y - size / 2 + 6, width: size, height: size))], merge: 16, bleed: 44)
                .overlay {
                    Image(systemName: symbols[selection]).font(.system(size: 19, weight: .semibold)).foregroundStyle(.white)
                        .contentTransition(.identity).position(x: x, y: y + 6)
                        // Gone while the bead is under, so the symbol changes unseen.
                        .opacity(1 - min(max(lift * 1.6, 0), 1))
                }
            }
        }
        .animation(still ? CrystalMotion.calm : .spring(response: 0.46, dampingFraction: 0.72), value: selection)
        .padding(.top, 14)
        .contentShape(Rectangle())
        .onTapGesture { point in
            let next = min(max(Int(point.x / cell), 0), symbols.count - 1)
            guard next != selection else { return }
            selection = next
            guard !still else { return }
            withAnimation(.easeOut(duration: 0.14)) { hop = 1 } completion: {
                withAnimation(.spring(response: 0.36, dampingFraction: 0.58)) { hop = 0 }
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    private var bar: CrystalLens {
        CrystalLens(CGRect(x: 0, y: 0, width: width, height: height), material: .clear.with { $0.lift = 0.12 })
    }
    private func bead(_ rect: CGRect) -> CrystalLens {
        var bead = CrystalLens(rect, material: .lens.with { $0.lift = 0.05 })
        bead.tint = tint.opacity(0.85)
        return bead
    }
}
