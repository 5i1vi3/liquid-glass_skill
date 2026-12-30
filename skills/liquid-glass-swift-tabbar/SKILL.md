---
name: liquid-glass-swift-tabbar
description: Liquid Glass tab bars and floating navigation bars in SwiftUI, with a draggable crystal lens that magnifies, bends and recolours the tabs under it, plus expanding name pill, liquid bead and neon night-glow styles. Use when the user wants a glass tab bar, bottom bar, nav bar or dock in a Swift app.
---

# Liquid Glass tab bars

**System or signature?** If the user asked for a custom or crystal bar, or the app already draws its own, build the signature one. Otherwise keep the system's. If the app needs minimise on scroll, a search tab, an accessory above the bar or the iPad sidebar, keep `TabView`, delete custom bar backgrounds, and stop here. See `../liquid-glass-swift/references/system-glass.md`.

For the signature bar, set up CrystalKit first (steps 1 to 3 of `../liquid-glass-swift/SKILL.md`), then:

```swift
content.safeAreaInset(edge: .bottom) {
    CrystalTabBar(selection: $tab, tabs: [
        .init(.home, "Home", symbol: "house.fill"), .init(.saved, "Saved", symbol: "heart.fill"),
    ], style: .glide, tint: .orange).padding(.horizontal, 20)
}
```

| Style | Motion | For |
|---|---|---|
| `.glide` | A lens larger than the bar slides under the finger. Glyphs take the tint only where it covers them, so a half-covered symbol is half coloured. | The default, and the closest to iOS |
| `.name` | The chosen tab opens to show its name | Three to five tabs with strong symbols |
| `.bead` | A drop rises from the bar, dips, crosses, and rises again | Playful apps. Never in a tool. |
| `.neon` | `.glide` with a tube of light around the lens, in the tint | Dark, evening or media apps |
| `.wave` | The whole outline is lit and swells over the chosen tab, which rides up with it | The same. Leave 20 points free above the bar. |

- Two to five tabs, one-word names, filled symbols.
- The lens bends the bar and its glyphs, not the page behind. The track is almost clear, so over a busy page put `.background(.black.opacity(0.25), in: .capsule)` behind the bar in dark, `.white.opacity(0.4)` in light.
- Pass the colour as `tint:`; `.tint(...)` doesn't reach a shader. For a colour per tab, pass the selected tab's.
- Names are 10 points, as in the system's bar. If the app has its own typeface, change the font in the copied file.
- When replacing a `TabView`, keep each screen alive as it did: a `ZStack` with opacity. When replacing a hand-made bar, leave its switching as it is.
- Keep the bar in place on deeper screens, and hide it under the keyboard.
