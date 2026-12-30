---
name: liquid-glass-swift-button
description: Clear crystal Liquid Glass buttons in SwiftUI or AppKit, with refraction, chromatic rim, swell on press and a streak of light on release. Use when the user wants glass, crystal or glossy buttons, icon buttons, floating action buttons or call-to-action buttons in a Swift app.
---

# Liquid Glass buttons

Set up CrystalKit first: steps 1 to 3 of `../liquid-glass-swift/SKILL.md`.

```swift
Button("Explore now") {}.buttonStyle(.crystal)
Button("Buy", action: buy).buttonStyle(.crystal(tint: .accentColor.opacity(0.55)))      // the one main action
Button { add() } label: { Image(systemName: "plus") }
    .buttonStyle(.crystal(circle: true)).accessibilityLabel("Add")
```

- **Inside a `CrystalStage`** the button bends the stage's backdrop. **Outside one** it is the system's `.clear` glass on 26 and later, and a lit outline before that. For buttons over a scrolling page, outside is right.
- Press swells the button by 5 points and deepens the bend. Don't add `scaleEffect(0.95)`: glass doesn't shrink.
- Light that follows the pointer: `.buttonStyle(.crystal).crystalLamp()`, or `.crystalPane(radius: 28).crystalLamp(radius: 28)` for a card. A pool of light lies under the pointer and catches the edges; the glass stays clear. On touch it follows the finger while it is down. Inside a scroll view on iOS, test that scrolling from the button still works.
- `.crystal(.prism)` for one hero button per screen.
- Neighbours that should run together: `CrystalStage(merge: 14)`.
- Strip the old styling from the label first: its padding, background, `clipShape`, shadow and `foregroundStyle`. A font set on the label itself wins over the style's.
- `material` (`.prism` and so on) and the release streak need a stage. System glass has its own press animation.
- `Link` can't take a button style: use a `Button` with `openURL`.
- Labels: semibold, full-strength `.primary`. Never put a grey label on clear glass.
- Toolbar buttons are already glass on 26 and later. Remove custom backgrounds there; don't add this style.

Check it at rest and pressed, over the lightest and darkest part of the page.
