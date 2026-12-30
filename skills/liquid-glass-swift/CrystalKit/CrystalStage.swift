import SwiftUI

/// Draws a backdrop and bends it under every `.crystalPane` in the content. This is how a button or card refracts
/// what is behind it: SwiftUI gives a shader no access to the page underneath, so the stage owns the page.
public struct CrystalStage<Backdrop: View, Content: View>: View {
    private let merge: Double
    private let backdrop: Backdrop
    private let content: Content

    /// `merge` above 0 lets panes closer than that many points run together.
    public init(merge: Double = 0, @ViewBuilder backdrop: () -> Backdrop, @ViewBuilder content: () -> Content) {
        self.merge = merge; self.backdrop = backdrop(); self.content = content()
    }

    public var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .environment(\.crystalStage, true)
            .backgroundPreferenceValue(PaneKey.self) { panes in
                GeometryReader { proxy in
                    backdrop
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .crystal(panes.map { pane in
                            var lens = pane.lens
                            lens.rect = proxy[pane.bounds]
                            return lens
                        }, merge: merge, bleed: 0)
                }
                .ignoresSafeArea()
            }
    }
}

struct Pane { var bounds: Anchor<CGRect>; var lens: CrystalLens }

struct PaneKey: PreferenceKey {
    static var defaultValue: [Pane] { [] }
    static func reduce(value: inout [Pane], nextValue: () -> [Pane]) { value += nextValue() }
}

extension View {
    /// Puts clear glass behind this view. On a `CrystalStage` it bends the stage's backdrop. Elsewhere it is the
    /// system's clear Liquid Glass, or a lit outline before iOS 26 and macOS 26; those use only `radius` and `tint`.
    public func crystalPane(_ material: Crystal = .clear, radius: CGFloat? = nil, tint: Color = .clear,
                            glow: Double = 0, sheen: Double = 0, opacity: Double = 1) -> some View {
        modifier(CrystalPane(material: material, radius: radius, tint: tint, glow: glow, sheen: sheen, opacity: opacity))
    }
}

private struct CrystalPane: ViewModifier {
    var material: Crystal, radius: CGFloat?, tint: Color, glow: Double, sheen: Double, opacity: Double
    @Environment(\.crystalStage) private var staged

    @ViewBuilder func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius ?? 1000, style: .circular)
        if staged {
            content.contentShape(shape).anchorPreference(key: PaneKey.self, value: .bounds) { bounds in
                var lens = CrystalLens(.zero, radius: radius, material: material)
                lens.tint = tint; lens.glow = glow; lens.sheen = sheen; lens.opacity = opacity
                return [Pane(bounds: bounds, lens: lens)]
            }
        } else if #available(iOS 26, macOS 26, visionOS 26, *) {
            #if os(visionOS)
            content.background(.ultraThinMaterial, in: shape)
            #else
            content.glassEffect(.clear.tint(tint == .clear ? nil : tint).interactive(), in: shape)
            #endif
        } else {
            content
                .background(tint, in: shape)
                .background(.white.opacity(0.08), in: shape)
                .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.8), .white.opacity(0.15), .white.opacity(0.55)],
                                                          startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1))
                .shadow(color: .black.opacity(0.2), radius: 8, y: 4)
        }
    }
}
