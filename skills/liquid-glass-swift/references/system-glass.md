# Apple's own glass (iOS 26, macOS 26 and later)

First choice for bars, sheets and anything over live content. Checked against the Xcode 27.3 SDK. If unsure of a name, search the installed SDK's `SwiftUI.swiftinterface` and `SwiftUICore.swiftinterface` rather than guess.

```swift
Text("Now playing").padding().glassEffect(.clear.interactive(), in: .capsule)   // clear, not .regular
Button("Play") {}.buttonStyle(.glass(.clear))                                   // .glassProminent for the main action
GlassEffectContainer(spacing: 16) {                                              // near pieces run together
    a.glassEffect().glassEffectID("a", in: space)
    b.glassEffect().glassEffectID("b", in: space)                                // and morph into each other
}
```

- `.clear` needs bold content or a dimmed page behind it. Apple's `.regular` adapts for legibility; use it for text-heavy bars.
- Apply `glassEffect` last, after padding and font. Several pieces go in one `GlassEffectContainer`: glass can't sample other glass.
- `glassEffectTransition(.materialize)` for glass that appears alone, `.matchedGeometry` between neighbours. `glassEffectUnion(id:namespace:)` joins pieces into one shape.
- Tint marks the one main action, nothing else.

## Getting it for free

Build with the current SDK, then **delete** what hides it: `toolbarBackground`, custom bar backgrounds, `UINavigationBarAppearance` fills, sheet backgrounds, hard-coded bar heights.

- Tab bar: `.tabBarMinimizeBehavior(.onScrollDown)`, `Tab(role: .search)`, `.tabViewBottomAccessory { }`.
- Toolbar: `ToolbarSpacer(.fixed)` splits groups; `.sharedBackgroundVisibility(.hidden)` frees an item from its group.
- Under bars: `.scrollEdgeEffectStyle(.soft, for: .top)`; `.backgroundExtensionEffect()` runs an image under a sidebar.
- AppKit: `NSGlassEffectView`, `NSGlassEffectContainerView`, `NSButton.bezelStyle = .glass`. UIKit: `UIGlassEffect(style: .clear)`.
- Wrap each use in `if #available(iOS 26, macOS 26, *)` when the app supports earlier systems.

## Sources

[Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass), [Applying Liquid Glass to custom views](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views), and, third party, [tab bar](https://liquidglassdesign.com/blog/liquid-glass-tab-bar) and [controls](https://liquidglassdesign.com/blog/liquid-glass-controls).
