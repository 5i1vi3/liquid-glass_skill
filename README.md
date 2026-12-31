# Liquid Glass skills

Skills for [Claude Code](https://code.claude.com/docs) that put clear, refracting glass into apps and websites. The glass bends what is behind it, splits colour at the edges and catches light. It is never frosted.

![Glass tabs, theme switches and night glow on the web, in dark and light](demo-css/shots/night-web.png)

<p>
  <img src="preview/rest.png" width="24%" alt="Swift controls at rest">
  <img src="preview/held.png" width="24%" alt="The same controls while held, turned to clear crystal">
  <img src="preview/light.png" width="24%" alt="Swift controls on a light background">
  <img src="preview/pieces.png" width="24%" alt="Orb, glass logo and floating tab bars">
</p>

## Install

```bash
git clone https://github.com/5i1vi3/liquid-glass_skill.git
cd liquid-glass_skill
mkdir -p ~/.claude/skills
ln -s "$PWD"/skills/* ~/.claude/skills/
```

Start a new Claude Code session afterwards. The skills are links to this folder, so keep it where it is; `git pull` updates them.

## Use

Type the skill's name, then what you want, eg:

```text
/liquid-glass-css make the buttons and menus on this page clear glass, with a violet rim
/liquid-glass-swift restyle the player screen
```

Or just ask for glass buttons, and Claude picks the skill.

| Skill | For |
|---|---|
| `liquid-glass-css` | Websites, and web pages inside apps (`WKWebView`) |
| `liquid-glass-swift` | A whole SwiftUI or AppKit app |
| `liquid-glass-swift-button` | Buttons |
| `liquid-glass-swift-menu` | Drop-down menus |
| `liquid-glass-swift-slider` | Sliders and mode pickers |
| `liquid-glass-swift-toggle` | Switches, and the theme switch with or without its glowing ring |
| `liquid-glass-swift-tabbar` | Tab bars, including the night glow |
| `liquid-glass-swift-surface` | Cards, panels and toasts |
| `liquid-glass-swift-orb` | A Siri-like orb |

The smaller Swift skills use files from `liquid-glass-swift`, so install them together.

## Requirements

- **Web**: plain CSS and JavaScript, with no dependencies or build step. Chrome bends the live page; Safari bends a copy of it. Written for Safari 16.1 and later, but not yet tested on Safari 16 to 18.
- **Swift**: iOS 17 or macOS 14 and later, and Apple's Metal Toolchain (`xcodebuild -downloadComponent MetalToolchain`, about 840 MB).

## Without Claude

- **Web**: copy the two files in `skills/liquid-glass-css/glass/`. Every control is listed in [controls.md](skills/liquid-glass-css/references/controls.md).
- **Swift**: run `skills/liquid-glass-swift/scripts/add.sh <app source folder>` to copy in CrystalKit.

## Demos

- `demo-css/index.html`: open it in a browser.
- `demo/CrystalDemo.xcodeproj`: every Swift control on iPhone, iPad and Mac. It uses CrystalKit directly, so it is the place to try a change.

Launch arguments for the Swift demo:

| Argument | Effect |
|---|---|
| `-page 1`, `-page 2` | Opens the second page, or the night page |
| `-held YES` | Freezes lenses as if touched |
| `-pose 0.4` | Stops lenses part-way |
| `-lamp YES` | Lights the lamps |
| `-light YES` | Light appearance |
| `-frozen YES` | Stops the moving background |
| `-snapshot /path.png` | Mac only: saves a picture and quits. System glass comes out blank. |

## License

[MIT](LICENSE)
