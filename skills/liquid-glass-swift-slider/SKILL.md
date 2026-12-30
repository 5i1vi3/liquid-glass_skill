---
name: liquid-glass-swift-slider
description: Liquid Glass sliders and mode pickers in SwiftUI or AppKit, including the iOS 27 beta 4 AirPods mode slider (solid pill that flashes, swells and turns to clear crystal with chromatic edges). Use when the user wants a glass slider, volume or brightness control, segmented control, or mode picker in a Swift app.
---

# Liquid Glass sliders and mode pickers

Set up CrystalKit first: steps 1 to 3 of `../liquid-glass-swift/SKILL.md`.

## Mode picker (iOS 27 beta 4)

```swift
CrystalModePicker("Listening mode", selection: $mode, modes: [
    .init(.off, "Off", symbol: "ear"), .init(.adaptive, "Adaptive", symbol: "person.fill.checkmark"),
])
```

Pass a colour as `tint:`; `.tint(...)` doesn't reach the pill. Two to four choices, each with a symbol and a short name. Measured from the reference recording, relative to the track height H:

| | At rest | Held |
|---|---|---|
| Pill | 1.2 H x 0.88 H, solid accent colour | 1.52 H x 1.14 H, taller than the track |
| Symbol | white, 1.05 | 1.3, rides with the lens |
| Track edge | hidden | pulled inside the lens, blue and orange where it bends |
| Touch | | white flash, held for a beat, gone in half a second |

The other symbols fade as the lens closes in and show small in its rim as it leaves. Choosing happens on release. Names sit under the track; leave about 38 points of side padding for long ones. Control Center is always dark, so on a card that imitates it set `.environment(\.colorScheme, .dark)`.

## Continuous slider

```swift
CrystalSlider("Volume", value: $volume, in: 0...100).tint(.orange)
```

- System `Slider` first on 26 and later. It also has tick marks and keyboard support.
- Use this one when people choose by looking at what is under the knob: colour, a waveform, a filmstrip. If the number is printed beside it, a solid knob is enough.
- It draws no labels.
- In a scroll view it takes the touch at once. Leave space at the sides.
