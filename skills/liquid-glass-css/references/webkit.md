# Two engines: what was tested, and what each can't do

`LiquidGlass.engine` is `'live'` in Chromium and `'copy'` elsewhere. Set it to `'copy'` before `start()` to see WebKit's method in Chrome.

## Feasibility, tested 30 December 2026

macOS 26.7.3, 2x display. WebKit: a real `WKWebView`, photographed through the window server. Chromium: 156, in the Claude app's browser.

| Technique | WebKit | Chromium |
|---|---|---|
| `backdrop-filter: url(#map)` | accepted by `CSS.supports` and the computed style, **draws nothing** (`invert(1)` on the same element works) | bends the live page |
| `filter: url(#map)` with `feImage` + `feDisplacementMap` on an element | works | works |
| Three displacement passes, one per colour, added with `feBlend screen` | works | works |
| `filterUnits="userSpaceOnUse"` on HTML | measured from the **page's** corner | measured from the element |
| `prefers-reduced-transparency` | not supported | supported |

So Chromium filters the backdrop, and WebKit filters a copy of the DOM behind the glass, laid out in a shadow root. Both read the same map. The light (rim, shadow, tint) is a separate canvas and the same in both.

## The demo, tested in both

Passed with real mouse and key events in WebKit, and with the browser's input in Chromium: menus (click, arrows, Return, Escape, type-ahead, above and below), `<select>` events, lens drag, slider, toggle, tabs, theme change, focus rings. The ring, both kinds of neon and the pointer light: moved by script and photographed part-way in WebKit; in Chromium neon, wave and pointer light were seen posed, the ring was not. WebKit only: scrolling, fixed glass bars, a 390 px window, Cadenza's own content policy plus `img-src data:`, and the three accessibility attributes.

WebKit speed, on a busy machine: start about 230 ms for 20 controls; lens drag 17 ms a frame (95th percentile 25); opening a menu 65 ms once. Scrolling with 20 controls over a fixed backdrop, and clicking through the ring, neon and wave tracks: 17 ms a frame (95th percentile 17 to 19), at most 4 late frames in 80. In Chromium the same page scrolls at 17 ms.

**Not tested:** macOS 13 to 15 and Safari 16 to 18 (features were chosen from support tables only), iOS and touch, Firefox, Google Chrome itself, Windows, VoiceOver and other screen readers, the real system accessibility switches, 1x displays.

## Limits of the copy

- **It is still.** It is retaken on scroll, resize, theme change (attributes on `<html>`), DOM changes and lens moves. Video, canvas and CSS animation behind glass freeze. Call `refresh()` after a change it can't see, such as new token values or a canvas redraw.
- **iframes and cross-origin images in canvas** can't be copied. Plain `<img>` can.
- **Rotated or scaled elements** behind the glass are drawn upright.
- **Nearest-pixel sampling.** Hard edges in the shoulder can look slightly stepped.
- **Selectors.** The copy carries computed styles, so page CSS doesn't reach it.
- **Copies take turns.** Each frame redraws only as many as fit, so on a fast scroll the bent image in some glass lags the page by a few frames.
- **Glass that is itself fixed** retakes its copy every scrolled frame. One bar is fine, twenty are not.

## If you change the copy code

- WebKit sizes a filter by every *layer* inside the element (positioned, clipped, see-through, transformed, canvas), ignoring clipping, and stretches the map to fit. Symptom: glass sheared or shifted. So the copy uses grid cells and margins only, and nothing larger than the glass may form a layer; under a moving lens nothing at all.
- The same goes for neighbours: a see-through icon in the control next door forms a layer inside this lens's copy and shifts it. Fade shapes by `stroke-opacity` and `fill-opacity`, never `opacity`.
- Never set a class or attribute that is already set on a page element while something moves. It counts as a change to the page and retakes every copy, each frame.
- The filter keeps its first drawing. Decode the map before setting `filter`, or the glass stays wrong until the next repaint.
- Use fractions for the filter region (`x=0 y=0 width=1 height=1`).
- A skipped control inside running text needs an empty box in its place, or the text around it wraps differently.
- A backdrop fixed to the window must be copied whole, or parts scrolled in later are missing.
- A menu opened from the keyboard under a resting pointer gets a `pointermove` in Chromium although nothing moved. Only a changed position may take the highlight.
- Copied form fields need `inert` and no `name`; a copied radio would uncheck the real one.

## Content security policy

`img-src data:` for the maps, `style-src 'unsafe-inline'`. Without `img-src data:` WebKit cuts off the right end of every control.
