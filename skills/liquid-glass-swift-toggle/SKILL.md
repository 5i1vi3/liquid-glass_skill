---
name: liquid-glass-swift-toggle
description: Liquid Glass toggles, switches and light/dark theme switches in SwiftUI or AppKit, with a knob that turns to clear refracting crystal when held, and a sun, eclipse, moon animation for themes, with or without a glowing metal ring. Use when the user wants a glass toggle, switch, theme switch or dark mode control in a Swift app.
---

# Liquid Glass toggles

Set up CrystalKit first: steps 1 to 3 of `../liquid-glass-swift/SKILL.md`.

```swift
CrystalToggle("Wi-Fi", isOn: $wifi).tint(.green)
CrystalThemeToggle(isDark: $isDark)                    // with the ring
CrystalThemeToggle(isDark: $isDark, style: .plain)     // without
```

**A plain setting:** on iOS 26, macOS 26 and later, `Toggle` already has a glass knob, stays in step with the system and costs nothing. Keep it in settings lists. `CrystalToggle` is for a clearer lens, for earlier systems, or beside other crystal controls. It draws no label, so put a `Text` next to it.

**A theme switch:** `CrystalThemeToggle` moves through an eclipse. The rays draw in, the disc goes black inside a thin ring of glowing metal, light flares at its upper right, then comes round and thickens into the moon. The ring follows the lens, so dragging slowly shows all of it; after a tap the lens takes its time so the ring can be seen. `.plain` has no ring: the sun turns into the moon directly, at normal speed. For quiet screens. For the system setting as a third choice, use `CrystalModePicker` with sun, circle and moon symbols.

**What a held knob must do:** swell past the track (38 x 24 to 56 x 38), turn from white to clear, show the track's end bent inside it, and turn white again only after it has arrived.

**AppKit, or below macOS 14:** Cadenza has a dependency-free three-stop version of the eclipse switch in Core Animation, `~/Developer/cadenza/Sources/Cadenza/LookSwitch.swift`. It has light and depth but no refraction.
