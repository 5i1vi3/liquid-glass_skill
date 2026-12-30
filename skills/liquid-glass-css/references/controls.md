# Controls

`LiquidGlass.start(scope?)` dresses everything marked `data-lg`. Each kind can also be called directly: `button(el)`, `track(el)`, `slider(input)`, `toggle(inputOrButton)`, `select(el)`, `pane(el)`, `menu(button, items)`. All are safe to repeat on the same element.

## Drop-downs

`select(el)` hides the native `<select>` (it stays in the document) and puts a glass button after it.

- The page keeps using the `<select>`: `el.value = 'x'`, `selectedIndex`, new options, `disabled` and `hidden` all show on the button. Choosing a row fires `input` and `change` on the `<select>`, only when the value really changed. Moving it takes the button along.
- Its name comes from `aria-label`, its `<label>`, or `title`. Give it one.
- `<optgroup>` and disabled options work. `multiple` and `size` do not: leave those native.
- Button: `role="combobox"`, `aria-expanded`, `aria-controls`, `aria-activedescendant`. Panel: `listbox` with `option`. Focus never leaves the button.

`menu(button, items)` is for actions: `role="menu"` with `menuitem`. `items` may be a function, read at each opening.

| Key | Closed | Open |
|---|---|---|
| Down, Up, Return, Space | opens | moves / chooses |
| Home, End | | first, last |
| a letter | opens and moves | next row starting with it; type fast for more letters |
| Escape | | closes, focus stays on the button |
| Tab | | value list: chooses the row, then moves on. Action menu: closes |

Disabled rows are skipped. The panel opens below, or above where there is more room, and closes when the page scrolls. Press, drag onto a row and let go also works.

## Tracks: segmented controls and tab bars

A lens lies over the chosen button. Drag it, click a button, or use the arrow keys. The script clicks the page's own button, and the page's handler sets the state; the lens follows `aria-pressed`, `aria-selected` or `aria-checked`.

At rest the lens is a quiet pill. Held, it lifts, magnifies, stretches with speed and thins by `LiquidGlass.squash(stretch)`.

### The eclipse ring

`data-lg-ring` is for a light/dark track: sun first, moon last, a middle stop is fine. As the lens travels, the sun's disc goes black inside a thin ring of metal, light flares at its upper right, then comes round and thickens into the moon. The ring follows the lens, so dragging slowly shows all of it; after a click the lens takes about 0.7 s instead of 0.4 to let it be seen. At rest there is no ring, only the page's own icon. Colours: `--lg-ring`, `--lg-ring-disc`. Without the attribute the lens carries the page's icons and nothing else.

### Night glow

`data-lg-neon` draws a tube of light around the lens and moves with it. `data-lg-neon="wave"` has no visible lens: the bar's outline is lit and rises over the chosen button, which rides up with it. Leave about 20 px free above a wave bar. Colours: `--lg-neon` for the glow, `--lg-neon-core` for the line; on pale pages it reads as a coloured outline, not as light.

## Light that follows the pointer

`data-lg-light` lets a pool of light lie under the pointer inside the glass, lights the edge nearest to it and, faintly, the one opposite. It starts when the pointer is within 110 px. The glass stays clear. On touch it shows only while pressed. Disabled controls and reduced transparency have none. Colour: `--lg-light`.

## Slider and toggle

The real `<input>` lies on top, transparent, so its keys, form value and events are the browser's own. Set the size on the wrapper (`.lg-range`, `.lg-switch`).

## Attributes on `<html>`

| Attribute | Effect |
|---|---|
| `data-lg-tone="light"` | tokens for pale pages |
| `data-lg-held` | freezes every lens held, for checking |
| `data-lg-motion="reduced"` | no bounce, stretch or flashes |
| `data-lg-transparency="reduced"` | solid panes in `--lg-solid`, no lens |
| `data-lg-contrast="more"` | outlined controls, denser menus, underlined row |

The last three also follow the system's media queries where the browser has them.
