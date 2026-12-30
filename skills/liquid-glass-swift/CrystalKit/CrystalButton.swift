import SwiftUI

/// A clear glass button. On a `CrystalStage` it bends the backdrop; elsewhere it is the system's clear glass.
public struct CrystalButtonStyle: ButtonStyle {
    var material: Crystal
    var tint: Color
    var circle: Bool

    public func makeBody(configuration: Configuration) -> some View { Face(style: self, configuration: configuration) }

    private struct Face: View {
        var style: CrystalButtonStyle
        var configuration: Configuration
        @State private var sheen = 0.0
        @Environment(\.accessibilityReduceMotion) private var still
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.crystalStage) private var staged

        var body: some View {
            let down = configuration.isPressed
            // System glass swells by itself.
            let swells = down && staged && !still
            configuration.label
                .font(.body.weight(.semibold))
                .padding(.horizontal, style.circle ? 0 : 24)
                .frame(width: style.circle ? 52 : nil)
                .frame(minHeight: 52)
                // The glass swells under the finger. It is thick, so it does not shrink.
                .padding(.horizontal, swells ? 5 : 0).padding(.vertical, swells ? 3 : 0)
                .crystalPane(style.material.with { if down { $0.depth *= 1.35; $0.lift += 0.10 } }, tint: style.tint, sheen: sheen, opacity: isEnabled ? 1 : 0.4)
                .padding(.horizontal, swells ? -5 : 0).padding(.vertical, swells ? -3 : 0)
                .opacity(isEnabled ? 1 : 0.5)
                .animation(still ? CrystalMotion.calm : (down ? CrystalMotion.press : CrystalMotion.release), value: down)
                .onChange(of: down) { _, down in
                    guard !down, !still else { return }
                    sheen = 0
                    withAnimation(.easeInOut(duration: 0.7)) { sheen = 1 }
                }
        }
    }
}

extension ButtonStyle where Self == CrystalButtonStyle {
    public static var crystal: CrystalButtonStyle { CrystalButtonStyle(material: .clear, tint: .clear, circle: false) }
    /// `tint` marks the one main action on a screen.
    public static func crystal(_ material: Crystal = .clear, tint: Color = .clear, circle: Bool = false) -> CrystalButtonStyle {
        CrystalButtonStyle(material: material, tint: tint, circle: circle)
    }
}
