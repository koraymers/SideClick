<div align="center">

# SideClick

**Native macOS Mouse Button Remapper, Radial App Wheel & Smooth Scrolling Utility**

[![macOS](https://img.shields.io/badge/macOS-13.0%2B-000000?logo=apple&logoColor=white)](https://github.com/koraymers/SideClick/releases)
[![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-arm64-F5AD14?logo=apple&logoColor=black)](https://github.com/koraymers/SideClick/releases)
[![Swift](https://img.shields.io/badge/Swift-6-FA7343?logo=swift&logoColor=white)](https://swift.org)
[![License: MIT](https://img.shields.io/badge/License-MIT-10B981.svg)](LICENSE)
[![Languages](https://img.shields.io/badge/Languages-8%20(EN%20%7C%20TR%20%7C%20ES%20%7C%20%E7%AE%80%E4%B8%AD%20%7C%20DE%20%7C%20FR%20%7C%20IT%20%7C%20RU)-3B82F6)](#languages)

Bind any keyboard shortcut, **F1–F12** key, or **built-in macOS actions** to your extra mouse buttons, launch apps/folders/files instantly with the frosted-glass **App Wheel**, and enjoy Trackpad-like smooth scrolling.

**100% Local Processing • Zero Telemetry • Zero Cloud Sync**

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/koraymers)

<br>

<img src="docs/screenshots/shortcuts.png" alt="SideClick Shortcuts and Interactive Mouse Map" width="820">

</div>

---

## Screenshots

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/shortcuts.png" alt="Interactive Mouse Map and Shortcuts"><br>
      <sub><b>Shortcuts &amp; Visual Mouse Map</b> — bind side, middle &amp; extra buttons with live press glow</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/app-wheel.png" alt="App Wheel Radial Launcher"><br>
      <sub><b>App Wheel (Radial Launcher)</b> — frosted-glass wheel for apps, folders &amp; files + Launchy JSON import/export</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/scrolling.png" alt="Smooth scrolling presets"><br>
      <sub><b>Smooth Scrolling</b> — iPhone-feel presets, 120 Hz physics &amp; modifier hotkeys</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/mouse-scroll-test.png" alt="Mouse Scroll Test"><br>
      <sub><b>Mouse Scroll Test</b> — live raw vs. smoothed waveform &amp; real-time event log</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/settings.png" alt="Settings, themes and quick controls"><br>
      <sub><b>Settings</b> — frosted glass themes, 8 accent colors, Global Pause Hotkey, Mini HUD &amp; startup controls</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/exceptions.png" alt="Per-app exceptions"><br>
      <sub><b>Exceptions</b> — Blacklist / Whitelist per-app overrides for scrolling &amp; shortcuts</sub>
    </td>
  </tr>
  <tr>
    <td align="center" colspan="2">
      <img src="docs/screenshots/permissions.png" alt="macOS System Permissions" width="60%"><br>
      <sub><b>Permissions</b> — minimum-scope local macOS permissions with live status</sub>
    </td>
  </tr>
</table>

---

## Installation

### Homebrew Cask (Recommended)

```bash
brew install --cask --no-quarantine koraymers/tap/sideclick
```

To update later:

```bash
brew upgrade --cask sideclick
```

> **Why `--no-quarantine`?** SideClick is currently ad-hoc signed while open-source and free. If you install via the DMG directly, run `xattr -dr com.apple.quarantine "/Applications/SideClick.app"` once if macOS Gatekeeper asks.

### Direct DMG Installer

1. Download the latest `SideClick-2.0.0.dmg` from [GitHub Releases](https://github.com/koraymers/SideClick/releases/latest) (see [CHANGELOG.md](CHANGELOG.md) for release notes).
2. Open the DMG and drag **SideClick.app** into **Applications**.
3. Launch **SideClick** — the guided onboarding wizard walks you through minimum macOS permissions step by step (it's skipped automatically once permissions are already granted).
4. Closing the window with the red button keeps SideClick running quietly in the **Menu Bar** (it only appears in the Dock while a window is open).

---

## Features

### Mouse Button Remapping & Visual Mouse Map
- **Interactive Visual Mouse Map:** See every bound mouse button (`M3`, `M4`, `M5`, and extra buttons `5–31`) on an interactive mouse diagram — physical button presses glow live, and clicking any button opens its shortcut editor directly.
- **Live Button Detection:** Press any middle, side, or extra mouse button (Buttons `2–31`) to bind it instantly. Left and right clicks are always protected for safety.
- **Modifier Combinations:** Combine `⌘`, `⇧`, `⌥`, `⌃` with any mouse button (e.g., `⌘ + Middle Click`).
- **Full Keyboard & F1–F12 Support:** Record any key on ANSI, ISO, or international keyboards — including `F1–F20` and Mac top-row media/volume/brightness/Mission Control/Spotlight keys, plus a quick **F1–F12 & Special Keys** picker.
- **50 Built-In Predefined Actions (8 Categories):**
  - **Navigation:** Back, Forward, **Browser Middle Click (Open Link in New Tab)**, New/Close/Reopen Tab, Reload, Next/Previous Tab, Find in Page
  - **Editing & Clipboard:** Copy, Paste, Cut, Undo, Redo, Select All, Save
  - **Desktop & Windows:** Mission Control, **Show App Windows (App Exposé)**, Show Desktop, Launchpad, Left/Right Space, Switch App, Minimize, Full Screen, Hide App
  - **Zoom:** Zoom In, Zoom Out, Actual Size
  - **Media, Volume & Brightness:** Play/Pause, Next/Previous Track, Volume Up/Down/Mute, Screen Brightness Up/Down, Keyboard Brightness Up/Down
  - **System & Tools:** Spotlight, Screenshot Selection/Toolbar, Lock Screen, Emoji Picker, Force Quit
  - **Mouse Macros:** Double Left Click, Send Middle Click
  - **SideClick Control:** **Open App Wheel**, Toggle Smooth Scrolling, Toggle Reverse Scrolling, Open Mouse Test
- **One-Click Presets:** Standard 5-Button Mouse, Productivity & Spaces, and Media & Copy/Paste (with confirmation dialog before replacing existing shortcuts).

### App Wheel (Radial App, Folder & File Launcher)
- **Instant Radial Donut Menu:** Hold `Fn (🌐)` (or double-press `Fn`, any custom keyboard shortcut, **Mouse Middle Click (M3)**, or any bound mouse button) to open a frosted-glass wheel right under your cursor or centered on screen.
- **Apps, Folders & Files:** Drag and drop `.app` bundles, folders, or files into your custom palette (up to 16 items), or press `Tab` while open to switch live between **Custom Palette**, **Running Apps**, **Clipboard History**, and **Recent Downloads**.
- **Dynamic Rings (Opt-In Clipboard & Recent Downloads):**
  - **Clipboard History Ring (Opt-In, off by default):** Keeps up to 8 copied plain-text items in RAM only while App Wheel is enabled (never written to disk; password managers like 1Password/Bitwarden are automatically filtered; enabling baselines the clipboard so earlier copies stay private). **Auto-paste (`⌘V`)** is also opt-in and verifies the destination app, topmost window, and Secure Event Input before pasting.
  - **Recent Downloads Ring (Opt-In, off by default):** Watches `~/Downloads` only after you enable it — click to open, `⌥+Click` to reveal in Finder, or drag out of a slice directly into any app.
- **Launchy JSON Compatibility:** Import and export wheel palettes directly in Launchy-compatible JSON format.
- **Deep Customization & Haptics:** Tiny → XLarge size presets, live dotted-grid preview, configurable **fade-in animation speed** (`Fast / Medium / Slow`), **Force Touch haptic feedback** (`Light / Medium / Strong` + slider), flick selection tolerance, `A–Z` / Arrow / `⌘H` keyboard navigation, and per-item or global window-hiding controls.

### Hover-to-Focus (Auto-Raise)
- **Focus Without Clicking:** Automatically focus and raise background windows under your cursor either **On Scroll Only** (zero accidental switches, minimal CPU) or **When Cursor Hovers** (configurable `150ms–1000ms` delay).
- **Smart Protections:** Automatically ignores Dock, Menu Bar, Notification Center, Spotlight, open context menus, and fullscreen games/videos, with per-app exclusions in **Auto-Focus** and **Exceptions**.

### Smooth & Reverse Scrolling (External Mouse Only)
- **Leaves Trackpad Untouched:** Automatically distinguishes discrete mouse wheels from built-in Mac Trackpads and Magic Mice.
- **Quick Scroll Presets + Custom Mode:** Choose *Default*, *iPhone Feel (Heavy)*, *Trackpad Smooth*, *Fast & Crisp*, *Classic (Raw)*, or **Custom** (which expands advanced Step, Speed & Duration sliders).
- **5 Quick Scroll Presets:** **iPhone Feel (Heavy — Default)**, Default Balanced, Trackpad Smooth, Fast & Crisp, and Classic (Raw).
- **120 Hz Inertia Physics:** Fine-tune `Step`, `Speed`, and `Duration` with zero idle CPU usage.
- **Scroll Modifier Hotkeys:**
  - `⇧ Shift` (**Toggle**): Convert vertical wheel scroll to horizontal scroll.
  - `⌥ Option` (**Dash**): Accelerate scroll speed by a configurable multiplier.
  - `⌃ Control` (**Block**): Temporarily bypass smoothing for raw discrete ticks.
- **Independent Axis Controls:** Reverse vertical, reverse horizontal, or block horizontal scroll.

### Per-App Exceptions, Live Mouse Test & Quick Controls
- **Blacklist / Whitelist Modes:** Override or exclude Smooth Scroll, Reverse Scroll, Button Remapping, and custom scroll physics per application (e.g., VS Code, Terminal, Figma, games).
- **Live Mouse Test:** Real-time waveform comparing raw wheel input vs. smoothed output, active frontmost app policy, and live mouse/scroll event log (can also pop out into a standalone window).
- **Frosted Glass Mini OSD HUD:** Brief (~1s) non-activating frosted glass confirmation pill at the bottom of your screen when toggling smooth/reverse scroll, switching presets, or pausing.
- **Global Pause Hotkey (`⌃⌥⌘P`):** Instantly pause or resume SideClick from any app (ideal for gaming or screen sharing) using macOS Carbon HotKeys without running a global keyboard tap.

### Native macOS Design & Privacy
- **Native macOS System Settings UI:** Clean two-pane frosted glass (`NSVisualEffectView`) layout with 4 surface styles, adjustable glass intensity, and **8 accent colors** (Amber default, Blue, Green, Cyan, Purple, Pink, Orange, Red).
- **100% Local & Private:** Zero servers, zero telemetry, zero internet connection required. Supports macOS's minimum-scope **Choose Apps** Accessibility workflow.

---

## Languages

SideClick automatically detects your macOS system language (falling back to English for other locales), and can also be switched manually in **Settings → Language**:

| Language | Code | Status |
|---|---|---|
| English | `en` | Full |
| Türkçe | `tr` | Full |
| Español | `es` | Full |
| 简体中文 | `zh-Hans` | Full |
| Deutsch | `de` | Full |
| Français | `fr` | Full |

---

## Build from Source & Tests

Requires macOS 13+ (Apple Silicon `arm64`) and Swift 6+ (Xcode Command Line Tools are sufficient).

```bash
# 1. Run exhaustive unit test suite (140 tests, works without full Xcode)
swift run SideClickVerify

# 2. Build & ad-hoc sign dist/SideClick.app
chmod +x Scripts/*.sh
VERSION=1.0.3 ./Scripts/build_app.sh

# 3. Create drag-and-drop installer dist/SideClick-1.0.3.dmg + SHA-256
VERSION=1.0.3 ./Scripts/create_dmg.sh
```

---

## Support & Contact

Built by **Koray Mersinli**.

- **Email / Feedback:** [koray.mers@outlook.com](mailto:koray.mers@outlook.com) *(or use **Settings → About & Contact** inside the app)*
- **Support Development:** [Buy Me a Coffee](https://buymeacoffee.com/koraymers)

## License

MIT License — see [LICENSE](LICENSE) for details.
