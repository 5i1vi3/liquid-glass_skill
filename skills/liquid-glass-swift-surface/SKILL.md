---
name: liquid-glass-swift-surface
description: Liquid Glass cards, panels, widgets, sheets, toasts and logo or symbol treatments in SwiftUI, with clear refracting panes, a droplet reveal animation and spectral text or icon splitting. Use when the user wants glass cards, glass panels, a crystal hero, a glass app icon look, prism or chromatic text, or glass that appears with a liquid animation in a Swift app.
---

# Liquid Glass surfaces

Set up CrystalKit first: steps 1 to 3 of `../liquid-glass-swift/SKILL.md`.

```swift
CrystalStage { Backdrop() } content: {
    VStack { ... }.padding(20).crystalPane(radius: 30)
    CrystalReveal(isShown: isSaved) { Text("Saved").padding(.horizontal, 32).padding(.vertical, 16) }
    Image(systemName: "music.note").crystalPrism(split)        // animate split from 1 to 0
}
```

- **Cards:** `.crystalPane(radius:)`. Bodies of text need `tint: .black.opacity(0.25)` in dark, `.white.opacity(0.35)` in light. Corner radius 24 to 34; anything inside it gets that radius minus the padding.
- **The backdrop** must be drawn by SwiftUI: images, gradients, shapes, `Canvas`, shaders. Not a list, map, video or web view. For those use `.glassEffect(.clear, in:)` without a stage.
- **Reveal:** sliver, bead, pane, then the label comes into focus. For things that arrive as a result: a toast, a player, a confirmation. Not for every card on a page.
- **Prism:** once, as a logo or number arrives. `withAnimation(.spring(response: 0.9, dampingFraction: 0.6)) { split = 0 }`. Leave it at 0 afterwards. Not on body text.
- **Sheets:** on 26 and later remove `.presentationBackground` and use `.presentationDetents([.medium, .large])`. The system insets the sheet and makes it glass.
- **App icons:** made in Icon Composer as layers, not in code.
- No pane inside a pane. Inside a card, use plain fills or a control's own lens.
