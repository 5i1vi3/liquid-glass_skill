---
name: liquid-glass-swift-menu
description: Liquid Glass drop-down menus, pop-up buttons and pickers in SwiftUI or AppKit, with a clear pane that grows out of its button and a crystal lens that follows the finger, pointer or arrow keys. Use when the user wants a glass dropdown, drop-down menu, select, pop-up button or context menu in a Swift app.
---

# Liquid Glass drop-downs

`Menu` and `Picker(...).pickerStyle(.menu)` are already glass on 26 and later. They also handle submenus, long lists, screen edges and VoiceOver. To get a clear button on them: `Menu("Sort") { ... }.buttonStyle(.glass(.clear))`.

Use `CrystalMenu` for a short flat list, up to about eight choices, that should match the crystal around it. Set up CrystalKit first (steps 1 to 3 of `../liquid-glass-swift/SKILL.md`).

```swift
CrystalMenu("Sort by", selection: $sort, options: [
    .init(.newest, "Newest first", symbol: "clock"), .init(.artist, "By artist", symbol: "music.microphone"),
])
```

- The pane grows out of the button. The lens covers one row, stretches as it moves to the next, and enlarges the text inside it.
- Press, slide and let go to choose in one gesture. Arrow keys, Return and Escape work. Letting go outside the list changes nothing.
- The pane is system glass, so it bends live content. Before 26 it is a thin material.
- It opens downwards from its leading edge and does not avoid screen edges. Near the bottom or trailing edge use `Menu`.
- It lies above its siblings only. If something else covers it, raise the whole row: `.zIndex(1)`.
- The rows are white on a darkened pane in both appearances. Keep the dark tint, or the text will not read on a pale page.
