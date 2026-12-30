---
name: liquid-glass-swift-orb
description: A Siri-like Liquid Glass orb in SwiftUI, a crystal sphere with a moving band of split light that reacts to voice level. Use when the user wants an assistant, AI, voice, listening, recording or thinking animation, or a glass sphere or orb in a Swift app.
---

# Liquid Glass orb

Set up CrystalKit first: steps 1 to 3 of `../liquid-glass-swift/SKILL.md`.

```swift
CrystalOrb(level: level).frame(width: 120)
```

The upper half is dark, the lower half clear, and a wave of light runs between them, splitting into colour as it swells. `level` (0 to 1) drives the size of the wave.

| State | `level` |
|---|---|
| Idle | 0.08 |
| Listening | the microphone, smoothed: `level += (input - level) * 0.25` per buffer |
| Thinking | 0.35, or a slow sine between 0.25 and 0.45 |
| Speaking | the output's loudness, smoothed |

- 60 to 180 points. Below 44 the wave is a line; use a symbol.
- One on a screen. It redraws on every frame, so remove it when it isn't needed.
- It is hidden from VoiceOver. Put the state in words next to it: "Listening".
- Under Reduce Motion the wave holds still and still grows with `level`.
- It is a drawing, not a lens: it does not bend the page behind it.
- Don't call it Siri or use it to stand in for Siri.
