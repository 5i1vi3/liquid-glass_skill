import SwiftUI

/// A drop-down that grows out of its button, with a lens that follows the finger or pointer down the list.
///
/// `Menu` and `Picker(.menu)` come first: they handle submenus, keyboards and screen edges. This one is for a short,
/// flat list that should look like the rest of the crystal. It opens downwards from its leading edge, above its siblings.
public struct CrystalMenu<Value: Hashable>: View {
    public struct Option {
        var value: Value, title: String, symbol: String?
        public init(_ value: Value, _ title: String, symbol: String? = nil) { self.value = value; self.title = title; self.symbol = symbol }
    }
    @Binding private var selection: Value
    private let title: LocalizedStringKey
    private let options: [Option]
    private let width: CGFloat
    #if os(macOS)
    private let row: CGFloat = 32
    #else
    private let row: CGFloat = 44
    #endif
    @State private var isOpen = false
    @State private var aim: CGFloat?
    @State private var heading: CGFloat = 1
    @Namespace private var space
    @FocusState private var hasKeys: Bool
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.crystalHeld) private var pinned

    public init(_ title: LocalizedStringKey, selection: Binding<Value>, options: [Option], width: CGFloat = 220) {
        self.title = title; _selection = selection; self.options = options; self.width = width
    }

    public var body: some View {
        label.hidden()
            .overlay(alignment: .topLeading) {
                Group {
                    if #available(iOS 26, macOS 26, *) {
                        #if os(visionOS)
                        plain
                        #else
                        GlassEffectContainer {
                            if isOpen {
                                list.glassEffect(.clear.tint(.black.opacity(0.28)), in: .rect(cornerRadius: 22)).glassEffectID("menu", in: space)
                            } else {
                                button.glassEffect(.clear.interactive(), in: .rect(cornerRadius: 22)).glassEffectID("menu", in: space)
                            }
                        }
                        #endif
                    } else {
                        plain
                    }
                }
                .fixedSize()
                .background { if isOpen { Color.clear.contentShape(Rectangle()).frame(width: 6000, height: 6000).onTapGesture { set(false) } } }
            }
            .zIndex(isOpen ? 1000 : 0)
            .onAppear { if pinned { isOpen = true } }
            .accessibilityRepresentation { Picker(title, selection: $selection) { ForEach(options, id: \.value) { Text($0.title).tag($0.value) } } }
    }

    @ViewBuilder private var plain: some View {
        if isOpen {
            list.background(.ultraThinMaterial, in: .rect(cornerRadius: 22)).shadow(color: .black.opacity(0.25), radius: 18, y: 8)
                .transition(.scale(scale: 0.4, anchor: .topLeading).combined(with: .opacity))
        } else {
            button.background(.ultraThinMaterial, in: .capsule).transition(.opacity)
        }
    }

    private var chosen: Int { options.firstIndex { $0.value == selection } ?? 0 }

    private var label: some View {
        HStack(spacing: 8) {
            Text(options.indices.contains(chosen) ? options[chosen].title : "").lineLimit(1)
            Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.semibold)).opacity(0.7)
        }
        .font(.body.weight(.medium)).padding(.horizontal, 18).frame(height: row).contentShape(Capsule())
    }

    private var button: some View { Button { set(true) } label: { label }.buttonStyle(.plain) }

    private func set(_ open: Bool) {
        withAnimation(still ? CrystalMotion.calm : .spring(response: 0.38, dampingFraction: 0.76)) { isOpen = open }
        aim = nil
    }

    private func index(_ y: CGFloat) -> Int { min(max(Int((y - 6) / row), 0), options.count - 1) }
    private func middle(_ i: Int) -> CGFloat { 6 + row * (CGFloat(i) + 0.5) }

    private var list: some View {
        let height = row * CGFloat(options.count) + 12
        return CrystalGlide(center: aim ?? middle(chosen), width: row, heading: heading, press: aim == nil && !pinned ? 0 : 1) { span, _, press in
            ZStack {
                ForEach(options.indices, id: \.self) { i in
                    HStack(spacing: 12) {
                        if let symbol = options[i].symbol { Image(systemName: symbol).frame(width: 22) }
                        Text(options[i].title).lineLimit(1)
                        Spacer(minLength: 8)
                        if i == chosen { Image(systemName: "checkmark").font(.footnote.weight(.bold)) }
                    }
                    .padding(.horizontal, 18).frame(width: width, height: row).position(x: width / 2, y: middle(i))
                }
            }
            .font(.body.weight(.medium)).foregroundStyle(.white)
            .frame(width: width, height: height)
            .crystal([lens(CGRect(x: 6, y: span.lowerBound, width: width - 12, height: span.upperBound - span.lowerBound), press)], bleed: 16)
        }
        .frame(width: width, height: height)
        .contentShape(.rect(cornerRadius: 22))
        .onContinuousHover { phase in
            if case .active(let point) = phase { follow(point.y) } else { aim = nil }
        }
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { follow($0.location.y) }
            .onEnded { touch in
                // Letting go away from the list changes nothing.
                if (-20...height + 20).contains(touch.location.y), (-40...width + 40).contains(touch.location.x) {
                    selection = options[index(touch.location.y)].value
                }
                set(false)
            })
        .sensoryFeedback(.selection, trigger: aim.map(index))
        .focusable().focusEffectDisabled().focused($hasKeys).onAppear { hasKeys = true }
        .onKeyPress(.downArrow) { step(1) }
        .onKeyPress(.upArrow) { step(-1) }
        .onKeyPress(.escape) { set(false); return .handled }
        .onKeyPress(.return) { selection = options[index(aim ?? middle(chosen))].value; set(false); return .handled }
    }

    private func step(_ by: Int) -> KeyPress.Result {
        follow(middle(min(max(index(aim ?? middle(chosen)) + by, 0), options.count - 1)))
        return .handled
    }

    private func follow(_ y: CGFloat) {
        let next = middle(index(y)), from = aim ?? middle(chosen)
        if next != from { heading = next > from ? 1 : -1 }
        aim = next
    }

    private func lens(_ rect: CGRect, _ press: CGFloat) -> CrystalLens {
        CrystalLens(rect, radius: 16, material: .mix(.flat, .lens.with { $0.bevel = 9; $0.zoom = 1.05; $0.lift = 0.14; $0.shadow = 0.4 }, press))
    }
}
