---
name: liquid-glass-css
description: Applies clear, glossy Liquid Glass (refraction, dispersion, chromatic edges, rim light, depth, fluid motion) to web interfaces with plain CSS and JavaScript, in Chrome and in Safari/WKWebView. Covers buttons, drop-down menus and existing <select> elements, toggles, sliders, segmented controls, tab bars, light/dark theme switches with an eclipse ring, neon night glow, and light that follows the pointer. Use when the user asks for liquid glass, crystal, clear or glossy glass, refraction, glass buttons, a glass menu or a glowing or neon tab bar, or "the glass look" in HTML, CSS, a website, a web app, or a Mac app whose window shows a web view. Not for SwiftUI or AppKit controls (liquid-glass-swift).
---

# Liquid Glass for the web

The look: clear crystal, never frosted. You see the page through it, bent at the shoulder, with colour only where a hard edge crosses the rim. If a result reads as "blurred translucent rectangle", it has failed. `backdrop-filter: blur()` is not this.

## 1. Look at the page first

- **Where it runs.** Chrome, Safari, or a `WKWebView` in an app. Check the oldest system it supports; the files here use nothing newer than Safari 16.1 (macOS 13.0).
- **What is behind the controls.** Glass over one flat colour bends nothing; only its rim, light and shadow show. If the page is flat, give the main screen a backdrop: two of the page's own colours in a slow gradient with one hard crease. Leave dense screens plain.
- **What glass is already there.** Remove old `backdrop-filter`, pseudo-element rims and `:active{scale}` from the same controls, or the two add up.
- **The content security policy.** The glass needs `img-src data:`, plus inline styles.

## 2. Add the files

Copy `glass/liquid-glass.css` and `glass/liquid-glass.js` into the project. No dependencies, no build step. If the page must be one file, inline both.

```html
<link rel="stylesheet" href="liquid-glass.css">
<script src="liquid-glass.js"></script>
<script>LiquidGlass.start()</script>   <!-- once the controls exist; safe to call again -->
```

Edit the copy in the project freely. Don't edit the skill's own copy unless the user asks to change the look everywhere.

## 3. Mark the controls

Keep the page's own elements, ids, handlers and labels. Add an attribute, and the matching class unless the page has its own size and type.

| Control | Markup |
|---|---|
| Button | `<button class="lg-button" data-lg="button">` (`.lg-round` for an icon, `.lg-strong` for the one hero) |
| Drop-down | `<select data-lg="select">`: keeps its id, value, options and events |
| Menu of actions | `LiquidGlass.menu(button, [{ label, action, icon, disabled, separator }])` |
| Segmented control | a box with `data-lg="track"` around the page's own buttons, chosen one `aria-pressed="true"` |
| Tab bar | `<div role="tablist" class="lg-tabs" data-lg="track">` with `role="tab"` and `aria-selected` |
| Slider | `<input type="range" data-lg="slider">` |
| Toggle | `<input type="checkbox" role="switch" data-lg="toggle">`, or a button with `role="switch"` |
| Panel | any box, `data-lg="pane"` |

Extras, each one more attribute:

| Effect | Add |
|---|---|
| Theme switch with a glowing metal ring: sun, eclipse, moon | `data-lg-ring` on a track. Leave it off for the plain version. |
| Night glow: a lit tube around the chosen tab | `data-lg-neon` on a track |
| Night glow: the whole outline lit, swelling over the chosen tab | `data-lg-neon="wave"` on a track |
| Light that follows the pointer | `data-lg-light` on a control, or on any box for everything in it |

Your code still sets `aria-pressed`, `aria-selected`, `value` and `checked`; the glass follows. Keys, ARIA and the full API: `references/controls.md`.

One strong piece of glass per screen, quiet glass around it. No glass on glass, except a lens on its own track. Neon is for dark screens, one per screen. Lists, articles and tables stay plain.

## 4. Tune with tokens

Set these on `:root` or one control. Don't rewrite the rules.

`--lg-depth` bend · `--lg-bevel` width of the shoulder, px · `--lg-dispersion` colour split · `--lg-rim` edge light · `--lg-edge` its colour (clear by default: white with a hint of blue) · `--lg-zoom` magnification · `--lg-lift` brightness inside · `--lg-shadow` · `--lg-tint` colour inside · `--lg-ink` text · `--lg-accent` · `--lg-focus` · `--lg-menu-tint` · `--lg-ring` metal · `--lg-neon`, `--lg-neon-core` · `--lg-light` · `--lg-frost` leave at 0

Pale page: `data-lg-tone="light"` on `<html>`. After changing tokens from script, call `LiquidGlass.refresh()`.

## 5. In a WKWebView

WebKit does not report Reduce Transparency to pages. Have the app read `NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency` and set `data-lg-transparency="reduced"` on `<html>`, again whenever it changes. `data-lg-motion="reduced"` and `data-lg-contrast="more"` exist too, for hosts that need them.

## 6. Look at it, in both engines

Chrome bends the live page. Safari can't, so there the glass bends a private copy of what is behind it. They fail differently: read `references/webkit.md` before debugging either, and never judge WebKit from Chrome.

`scripts/webview.swift` drives a real `WKWebView` with real mouse and key events and photographs its window; its header says how. Check:

- At rest, held (`data-lg-held` on `<html>` freezes every lens) and with a menu open.
- Each theme, over the busiest and the plainest part of the page.
- After scrolling, after a theme change, and at a narrow width.
- Keyboard only: Tab, arrows, Return, Escape, typing a letter in a menu. The focus ring must show.
- Text on glass still reads. If not, darken `--lg-tint` before thinking of frost.
- Reduced motion, reduced transparency, more contrast.

## Traps

- **`CSS.supports('backdrop-filter','url(#a)')` is true in WebKit, which then draws nothing.** Detect the engine, not the feature.
- **Opacity, filter or a mask on an ancestor cuts Chrome's glass off from the page.** Fade the leaves instead.
- **In WebKit, repainting a large backdrop in changing colours stutters.** Keep one still picture per theme and cross-fade their opacity. During a theme fade the glass shows the page straight through and takes its copy afterwards; only the lens in use keeps up.
- **Text that changes on every key sits under or beside glass?** Put `data-lg-skip` on it: it is left out of the copies and no longer makes them retake. Text fields are copied as plain boxes.
- **In WebKit the copy is still.** Video, canvas and CSS animation behind glass freeze until `LiquidGlass.refresh()`. Don't put glass over constant movement there.
- **`takeSnapshot` and headless captures don't match the window** for filters. Photograph the window.
