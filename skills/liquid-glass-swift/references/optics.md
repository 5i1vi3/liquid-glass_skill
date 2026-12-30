# Optics

What makes it read as crystal, in order of effect. Change one value at a time and look.

| `Crystal` value | What you see | Range |
|---|---|---|
| `depth` | How hard the shoulder bends the page. The main dial. | 0.6-1.0 buttons and cards, up to 1.6 for a hero |
| `bevel` | Width of the shoulder in points. Small is a thin plate, large is a solid drop. | 10-24 panes, 100 (capped at half the height) for a lens |
| `dispersion` | Colour split. Visible only where a contrasting edge crosses the shoulder. | 0.3-0.5 quiet, 1 lens |
| `rim` | The bright hairline, strongest towards and away from the light | 0.7-1.1 |
| `zoom` | Magnification in the middle | 1 panes, 1.15-1.5 lenses |
| `lift` | White that separates glass from page | 0.02-0.10, up to 0.2 held |
| `shadow` | Height above the page | 0.4-0.8 |
| `frost` | Blur. This is what makes glass look like plastic. | 0. Up to 4 if text fails to read and a tint didn't help |

Presets: `.clear`, `.lens`, `.prism` (one per screen), `.flat` (what a held lens morphs out of). Derive with `.clear.with { $0.depth = 1.2 }`.

## How the shader works

1. **Refraction.** Snell's law through a rounded shoulder, index 1.5. It pushes sampling *outwards*, so a track's edge appears inside the lens, pulled in, and the page outside squeezes into the rim. That inner contour is the strongest sign of real glass.
2. **Dispersion.** Seven wavelengths, each with its own index, weighted so that white stays white. Red bends least.
3. **Light.** One direction for the whole screen: `\.crystalLight`, by default from the top left. The rim is brightest facing it and again on the far side, where a solid piece of glass gathers light.
4. **Rim.** A dark hairline outside, a bright one inside. The dark one is what holds the shape on a pale page.
5. **Shadow.** Falls away from the light.

## The backdrop does half the work

Glass needs something to bend: folds, a photograph, a hard edge, large type. On a flat page add a slow gradient with one or two sharp creases rather than more effects on the glass. Grain belongs on the backdrop, never on the glass.

## From Figma's glass panel

Light -45 degrees is the default `crystalLight`. Refraction 80-95 is `depth` 1.0-1.4. Depth 20 is `bevel` about 16. Dispersion 50 is `dispersion` 0.5. Frost 4 or less is `frost` 0. These are matches by eye.

## Cost

One pass per stage and per control. Only pixels near an edge take seven samples. Keep a stage to about eight panes. On long lists use system glass.
