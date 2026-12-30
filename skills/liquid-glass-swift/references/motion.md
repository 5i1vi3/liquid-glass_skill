# Motion

Glass is thick and wet. It swells when touched, stretches when pulled, and settles once. It never fades between states and never shrinks under a finger.

| Moment | What happens | In CrystalKit |
|---|---|---|
| Touch | The solid knob swells past its track, flashes white for a beat, turns clear | `CrystalMotion.press`, `.flash` |
| Travel | The leading edge goes first and the trailing edge catches up, so the lens grows longer and thinner | `.lead`, `.trail`, `squash(stretch:)` |
| Pass over a glyph | It bends into the rim, small; the glyph in the lens is large | the shader |
| Let go | Travels to the nearest stop, stays clear until it arrives, then turns solid | `.release` |
| Button release | One streak of light crosses the face | `sheen` |
| Arrival | Sliver, bead, full pane; the label comes into focus last | `CrystalReveal` |
| Logo or symbol | Starts as a split spectrum and closes to white | `.crystalPrism(amount)` |
| Theme change | Slower than other travel, so the eclipse can be seen | `.slowLead`, `.slowTrail` |
| Reduce Motion | 0.2 s ease, no stretch, no flash, no streak | `.calm` |

## Rules

- Springs only, damping 0.6-0.8. Below 0.55 it is rubber; above 0.9 it is plastic.
- Move the two edges with separate springs. One spring on the centre plus a scale effect looks like a sticker.
- Interruptible: a second touch picks the lens up from where it is.
- Nothing loops except the orb. Idle glass is still; the backdrop may move slowly.
- One haptic per stop crossed (`.selection`).

## Making a social-media concept look native

| Concept | Native version |
|---|---|
| Ball hopping above the bar | The bead stays joined to the bar and only dips as it crosses (`CrystalTabBar(style: .bead)`) |
| Notch cut in the bar | The same bead; the bar's outline rises around it |
| Name pill in a bright colour | Clear pill, name in the tint colour (`.name`) |
| Neon rim all the way round | Everyday bars: a rim that follows one light. Where glow is wanted, on dark screens: `.neon` or `.wave`, one per screen |
| Button that leans towards the pointer | The button stays; the light in it moves (`.crystalLamp()`) |
| Constant shimmer | One streak, after a release |
