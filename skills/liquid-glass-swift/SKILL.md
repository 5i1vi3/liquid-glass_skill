---
name: liquid-glass-swift
description: Applies clear, glossy Liquid Glass (refraction, dispersion, chromatic edges, rim light, depth, fluid motion) to a SwiftUI or AppKit app, using Apple's own glass where it fits and the bundled CrystalKit Metal shaders where it doesn't. Use when the user asks for liquid glass, crystal, clear or glossy glass, refraction, a glass redesign, or "the glass look" in a Swift, SwiftUI, iOS, iPadOS or macOS app, and for any single glass control in one. Not for CSS, web or Electron.
---

# Liquid Glass for Swift

The look: clear crystal, never frosted. You see the page through it, bent at the shoulder, with colour only where a hard edge crosses the rim. If a result reads as "blurred translucent rectangle", it has failed.

## 1. Look at the app first

Find the deployment target, SwiftUI or AppKit, the project type (Xcode or `Package.swift`), and every place with buttons, toggles, sliders, pickers, menus, tabs, cards and sheets. Find what sits behind them. Glass over a flat colour shows nothing, so note which screens have an image, gradient or scrolling content.

If the interface is a web view (`WKWebView` showing HTML), its controls are not Swift. Say so, and do only the native parts.

## 2. Choose a tier for each control

| Control | Use | Why |
|---|---|---|
| Navigation bars, toolbars, sheets, tab bars, sidebars | System (`references/system-glass.md`) | Already glass on 26+. Remove custom backgrounds so it shows. |
| Buttons and cards over your own backdrop | `CrystalStage` + `.crystal` / `.crystalPane` | Real refraction of that backdrop, on iOS 17 / macOS 14 and later |
| Buttons and cards over live, scrolling or UIKit content | System `.glassEffect(.clear.interactive())` | A shader can't read that content; the system can |
| Mode choice, segmented control | `CrystalModePicker` | The iOS 27 beta 4 behaviour. No system control has it. |
| Slider, toggle | System first. `CrystalSlider`, `CrystalToggle` for a clearer lens or earlier systems | |
| Light/dark switch | `CrystalThemeToggle` | Sun, eclipse with a glowing metal ring, moon. `style: .plain` without the ring. |
| Drop-down | `Menu` first. `CrystalMenu` for a short flat list | |
| Signature tab bar | `CrystalTabBar` | Drag lens; `.neon` and `.wave` glow for dark screens. `TabView` if it needs minimising, search or a sidebar. |
| Light that follows the pointer | `.crystalLamp()` on a crystal button or pane | |
| Assistant, voice, recording | `CrystalOrb` | |

One shader-drawn hero per screen, then quiet glass around it. No glass on glass, except a lens on its own track. Glass is for controls and navigation; lists, articles and tables stay plain.

For one kind of control, the matching skill has the details: `liquid-glass-swift-button`, `-toggle`, `-slider`, `-tabbar`, `-menu`, `-surface`, `-orb`. When restyling a whole app, read the ones you need from the folders next to this one.

## 3. Add CrystalKit

```bash
<this skill's folder>/scripts/add.sh <app source folder>
```

It copies `CrystalKit/` in and checks for Apple's Metal Toolchain, which any `.metal` file needs. If that is missing, the fix is an 840 MB download: ask the user before running it.

- Xcode project with synchronized folders (Xcode 16 and later): nothing more to do, as long as the folder path in the project exists on disk. Older projects: add the folder to the target.
- `Package.swift`: add `resources: [.process("CrystalKit/Crystal.metal")]` to the target. If a script assembles the `.app`, it must also copy `<Package>_<Target>.bundle` into `Contents/Resources`.
- Needs iOS 17 or macOS 14. If the app supports earlier systems, ask before raising the minimum; otherwise keep its existing controls there with `if #available`.
- AppKit: host a control with `NSHostingView(rootView:)`. In a toolbar, set `item.isBordered = false`, or macOS puts a second pane behind it.

Edit the copy in the app freely. Don't edit the skill's own copy unless the user asks to change the look everywhere.

## 4. Build it

Keep the app's names, bindings, actions, tint and layout. Replace the control, not the logic. If a page is flat, give only its main screen a backdrop (two of the app's own colours in a slow gradient with one crease) and leave dense screens plain. Then tune with `references/optics.md` and `references/motion.md`.

```swift
CrystalStage {
    Image("Cover").resizable().scaledToFill()      // what the glass bends
} content: {
    VStack {
        CrystalModePicker("Listening mode", selection: $mode, modes: [
            .init(.transparency, "Transparency", symbol: "person.wave.2.fill"),
            .init(.adaptive, "Adaptive", symbol: "person.fill.checkmark"),
        ])
        Button("Explore now") { explore() }.buttonStyle(.crystal)
    }
}
```

## 5. Look at it

Build, run and take screenshots. A passing build says nothing about glass, and an Xcode project with a wrong folder path passes with no Swift in it: confirm the app contains `default.metallib`. Check:

- At rest, and held: `.environment(\.crystalHeld, true)` freezes every lens in its held state. `\.crystalPose` (0 to 1) stops them part-way, and `\.crystalLampPose` lights the lamps.
- Light and dark, over the busiest and the plainest part of the page.
- Mid-motion: record the simulator and look at single frames. The lens should stretch, not teleport.
- Text on glass still reads. If not, darken the pane (`tint: .black.opacity(0.25)`) before adding frost.
- Reduce Motion, Reduce Transparency and Increase Contrast. CrystalKit handles all three; anything you wrote yourself must too.

## Traps

- **`.compositingGroup()` before `.layerEffect`.** Without it SwiftUI runs the shader once per subview: visible blocks, double light. CrystalKit does this; do it in any shader you add.
- **A shader sees only the view it is applied to.** Text fields, lists, web views, video and system glass can't go inside `.crystal(...)` or a `CrystalStage` backdrop. Put them in the stage's content instead.
- **`ImageRenderer` draws system glass blank.** Use the simulator for screenshots of it.
- **Shader arguments don't animate.** Go through `CrystalLens`, which does.
- **Drags start at once.** In a scroll view, leave room beside the sliders for scrolling.
