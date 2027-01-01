<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/brand/SideClick-banner-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/brand/SideClick-banner-light.png">
  <img alt="SideClick — All-in-One macOS Productivity Studio" src="docs/brand/SideClick-banner-dark.png" width="520">
</picture>

# SideClick

**All-in-One, Privacy-First Native macOS Productivity & Desktop Enhancement Suite**

[![macOS](https://img.shields.io/badge/macOS-13.0%2B-000000?logo=apple&logoColor=white)](https://github.com/koraymers/SideClick/releases/latest)
[![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-arm64-6D4AFF?logo=apple&logoColor=white)](https://github.com/koraymers/SideClick/releases/latest)
[![Swift](https://img.shields.io/badge/Swift-6-FA7343?logo=swift&logoColor=white)](https://swift.org)
[![License: MIT](https://img.shields.io/badge/License-MIT-10B981.svg)](LICENSE)
[![Languages](https://img.shields.io/badge/Languages-8%20(EN%20%7C%20TR%20%7C%20ES%20%7C%20%E7%AE%80%E4%B8%AD%20%7C%20DE%20%7C%20FR%20%7C%20IT%20%7C%20RU)-3B82F6)](#languages)
[![Privacy](https://img.shields.io/badge/100%25%20Local-Zero%20Background%20AI-8B6EFF)](#privacy-first--least-privilege-architecture)


> ### ⭐ Support SideClick with a GitHub Star
> **If SideClick helps replace multiple separate utilities on your Mac, please consider giving it a ⭐ [Star on GitHub](https://github.com/koraymers/SideClick)!**
> It keeps the project discoverable and motivates ongoing development.


SideClick started as a mouse remapper and grew into **one calm, native Swift 6 desktop suite** that brings together **11 everyday macOS productivity tools** — Window Manager, multi-window Cmd+Tab Switcher, Dock Previews & Widgets, Mouse Button Remapping, 120 Hz Smooth Scrolling, Radial App Wheel, Gestures & Macros, Focus & Indicator Shield, Contextual Text Bar, System Tools, and Unified Settings.

**100% Local Processing • Zero Background AI • Zero Telemetry • Least-Privilege Permissions**

[![Star on GitHub](https://img.shields.io/github/stars/koraymers/SideClick?style=for-the-badge&logo=github&label=Star%20on%20GitHub&color=6D4AFF)](https://github.com/koraymers/SideClick)
[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/koraymers)

<sub>SideClick is <b>100% free, open-source, and non-profit</b>. Every coffee simply helps cover the AI and development tooling costs used to keep building, testing, and maintaining this project.</sub>

<br><br>

<img alt="SideClick v2.3.0 — All-in-One macOS Productivity Studio" src="docs/screenshots/01_buttons.png" width="880">
</div>

<div align="center">
</div>

---

## Why SideClick? One Lightweight App Instead of Ten

Instead of installing, paying for, and granting system permissions to a dozen separate background utilities, SideClick unifies your daily macOS workflow inside a single **open-source, native, WCAG 2.1 AA Studio v2.0** app:

| Workspace | Replaces / Combines | Highlights |
|---|---|---|
| **Buttons** | Mouse remappers & vendor suites | Zero-TCC hardware detection, per-app profiles, 50+ macOS actions, Click-Type slots |
| **Point & Scroll** | Smooth scrollers & pointer tuners | 120 Hz ProMotion wheel physics, Sniper precision mode, 8 advanced filters, tilt/edge scroll |
| **App Wheel** | Radial launchers & quick pickers | Frosted-glass launcher, nested sub-wheels, RAM-only Clipboard & Downloads rings |
| **Window Manager** | Keyboard snappers & drag-to-snap tools | Halves/quarters/thirds/grids, multi-display, tile/cascade, Todo lane, live simulators |
| **Cmd+Tab** | Multi-window app switchers | 5 layouts (Thumbnails, Stage, List, Icons, Titles), fuzzy/Pinyin search, browser tabs |
| **Preview** | Dock hover previews & mini widgets | Live Dock cards, Folder Pop, Media + opt-in lyrics, Calendar, Dock indicator, Modifier+Drag |
| **Automations** | Gesture & macro engines | 4/8-way mouse gestures with Compass HUD, Auto-Scroll, 50-step async macros |
| **Focus & Shield** | Auto-raise, menu bar & indicator tools | Hover-to-Focus, Menu Bar Hover Reveal, per-app exceptions, Protection Indicator Shield |
| **Text Bar** | Selected-text action bars | Local text transforms, Auto Suggestions, custom search engines, opt-in AI providers |
| **System Tools** | Telemetry & quick desktop toggles | Live CPU/RAM/Disk, Keep Awake, Hide Dock/Menu Bar/Desktop, Mirror, Flashlight, safe cleanup |
| **Settings** | Theme, language & backup manager | Auto/Light/Dark, 8 accents, 8 languages, Mini OSD HUD, `sideclick://settings`, safe backups |

---

## Privacy-First & Least-Privilege Architecture

Giving a productivity app input and window permissions requires real trust. SideClick is engineered from day one so you **never** have to sacrifice privacy for convenience:

- **100% Local Processing:** Every button remap, scroll calculation, window snap, switcher search, gesture, macro, and local text transform runs strictly on your Mac. There is **zero telemetry**, **zero analytics**, **zero user accounts**, and **zero cloud sync**.
- **Zero Silent or Background AI:** SideClick **never** runs AI in the background, never monitors your activity, and never sends keystrokes, screenshots, or clipboard content to any AI service. Even Text Bar's AI providers are **strictly OFF by default** and only activate if you explicitly enter your own API key, opt in to online actions, and click an AI button on selected text.
- **Permissions Strictly for Features You Enable:** SideClick **never** requests Full Disk Access or unrelated system privileges. Every macOS permission is requested **just-in-time** only when you switch on the exact feature that needs it:
  - **Accessibility (Minimum Scope):** Required only for input remapping, smooth scrolling, and window management. Supports minimum-scope app selection.
  - **Zero-TCC Hardware Detection:** External mouse discovery and extra button-count detection read IORegistry / IOHID directly without triggering permission prompts.
  - **Screen Recording (Optional):** Requested only if you want live window thumbnails in **Cmd+Tab**, **Preview**, or **Layout Helper**. **Titles** and **App Icons** switcher layouts work cleanly without Screen Recording.
  - **Camera (Optional):** Used strictly when you open **Mirror** inside **System Tools** for a local live preview — never recorded or transmitted.
  - **Calendar (Optional):** Requested only if you turn on the Calendar agenda widget in **Preview**.
  - **Automation (Optional):** Requested per browser/player only if you enable browser tab search in **Cmd+Tab** or media controls in **Preview**.
  - **`~/Downloads` & Scoped File Access (Optional):** Requested only when turning on the **Recent Downloads** ring in **App Wheel** or selecting specific preference files via `NSOpenPanel` for **Protection Indicator Shield** (OFF by default, zero subprocesses while off).
  - **RAM-Only Clipboard History (OFF by Default):** Never written to disk, automatically wiped on sleep/screen lock, skips password-manager content, and verifies target window + `!IsSecureEventInputEnabled()` before optional Auto-Paste (`⌘V`).
- **Transparent, Minimal Network Policy:** No background data ever leaves your Mac. Optional outbound connections happen **only** when enabled by you (update check against GitHub Releases, opt-in `lrclib.net` lyrics, opt-in currency rates / web search / user-configured AI in Text Bar).
- **Secure Input & Primary Click Safety:** SideClick never listens to `keyDown` in its permanent tap, destroys temporary shortcut-capture listeners immediately on blur/cancel/timeout, pauses macro typing inside password fields, and **never** intercepts primary Left (`0`) or Right (`1`) clicks.

See [THREAT-MODEL.md](THREAT-MODEL.md) and [SECURITY_AUDIT.md](SECURITY_AUDIT.md) for full details.

---

## Screenshots (v2.3.0)

Captured live from **SideClick v2.3.0 (Build 34)** across all 11 workspaces:

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/01_buttons.png" alt="Buttons & Sculpted Mouse Hero"><br>
      <sub><b>1. Buttons</b> — floating callouts, hardware detection &amp; per-app profiles</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/02_point_and_scroll.png" alt="Point & Scroll Workspace"><br>
      <sub><b>2. Point &amp; Scroll</b> — external mouse physics, Sniper mode &amp; Live Scroll Test</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/03_app_wheel.png" alt="App Wheel Radial Launcher"><br>
      <sub><b>3. App Wheel</b> — interactive donut preview, dynamic rings &amp; haptics</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/04_window_manager.png" alt="Window Manager Workspace"><br>
      <sub><b>4. Window Manager</b> — live layout simulator, presets &amp; edge snapping</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/05_cmd_tab.png" alt="Cmd+Tab Window Switcher"><br>
      <sub><b>5. Cmd+Tab</b> — 5 layouts, compact live preview &amp; appearance presets</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/06_preview.png" alt="Dock Preview Workspace"><br>
      <sub><b>6. Preview</b> — live Dock previews, Folder Pop, Media &amp; Calendar widgets</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/07_automations.png" alt="Automations — Gestures & Macros"><br>
      <sub><b>7. Automations</b> — directional gestures cross-pad &amp; multi-step macros</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/08_focus_and_shield.png" alt="Focus & Shield Workspace"><br>
      <sub><b>8. Focus &amp; Shield</b> — Auto-Focus, Menu Bar Hover Reveal &amp; Indicator Shield</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/09_text_bar.png" alt="Text Bar Workspace"><br>
      <sub><b>9. Text Bar</b> — contextual floating bar, Auto Suggestions &amp; custom order</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/10_system_tools.png" alt="System Tools Workspace"><br>
      <sub><b>10. System Tools</b> — live CPU/RAM/Disk telemetry, quick controls &amp; cleanup</sub>
    </td>
  </tr>
  <tr>
    <td align="center" colspan="2">
      <img src="docs/screenshots/11_settings.png" alt="Settings Workspace" width="50%"><br>
      <sub><b>11. Settings</b> — appearance, 8 accents, 8 languages, devices &amp; permissions</sub>
    </td>
  </tr>
</table>

---

## Complete Feature Overview

### 1. Buttons — Mouse Remapping & Per-App Profiles
- **Automatic Hardware Detection (Zero-TCC):** Detects connected external mice and real extra button counts via IORegistry / IOHID — shows a Logitech badge when applicable and a calm no-mouse state when detached.
- **Interactive Mouse Hero & Inline Popovers:** Floating callouts pointing to each physical button (`M3`, `M4`, `M5`, and extra buttons `5–31`) with direct radio binding popovers. Left and Right clicks are always protected.
- **Click-Type Slots:** Independent bindings for **Single Click**, **Double Click**, and **Hold** with zero latency penalty when Double Click is unset.
- **50+ Built-In Actions (8 Categories):** Navigation, Editing & Clipboard, Desktop & Windows, Zoom, Media/Volume/Brightness, System & Tools, Mouse Macros, and SideClick Control.
- **International Key & F1–F20 Capture:** Supports ANSI/ISO/international layouts and media keys, plus conflict detection.
- **Per-App Profiles & 8 Starter Templates:** `App > Device > Global` precedence with templates for *Chrome*, *Safari*, *Arc*, *Figma*, *VS Code*, *Xcode*, *Finder*, and *Video Editors*, plus an optional default-OFF Logitech module.

### 2. Point & Scroll — External Mouse Physics & Precision
- **Trackpad & Magic Mouse Stay Native:** Isolates external mouse wheels with per-device vertical/horizontal direction toggles.
- **120 Hz ProMotion Smooth Scrolling:** Tunable `Step`, `Speed`, and `Duration` with quick presets (*iPhone Feel*, *Balanced*, *Trackpad Smooth*, *Fast & Crisp*, *Classic Raw*) and inline **Live Scroll Test**.
- **Pointer Precision & Sniper Mode:** *Mac Default*, *Like Windows*, and *Precision* curves plus hold-to-slow **Sniper Mode** (30–70%, default 40%). Restores macOS defaults automatically on Pause/Quit.
- **8 Opt-In Scroll Filters:** Precision modifier, end-of-page bounce, instant glide stop, VM/Remote Desktop reversal guard, automated scroll filter, sticky modifiers, `⌘ + scroll` pinch zoom, and reverse-pulse filtering.
- **Tilt & Screen-Edge Scroll:** Horizontal/tilt actions and edge/Menu Bar volume & brightness scrolling (paused in fullscreen).

### 3. App Wheel — Radial Launcher & Dynamic Rings
- **Flexible Triggers:** Hold `Fn`, double-press `Fn`, custom hotkey, or **Middle Click (M3)** to summon a frosted-glass wheel under your pointer or centered on screen.
- **Rich Slices & Sub-Wheels:** Mix `.app` bundles, folders, files, built-in actions, Macros, Apple Shortcuts (`shortcuts://`), validated `https://` links, and up to **2-level nested sub-wheels**. Includes haptics, animation speed, size presets, keyboard navigation, and hardened Launchy JSON import/export.
- **Opt-In Dynamic Rings:** Switch between **Custom Palette**, **Running Apps**, **Clipboard History** (OFF by default, RAM-only, password-safe), and **Recent Downloads** (OFF by default, `⌥+Click` reveal or drag straight into any app).

### 4. Window Manager — Snapping, Tiling & Simulators
- **Default Off & Empty Shortcuts:** Starts clean with zero hijacked keys; 1-click **Standard (`⌃⌥`)**, **Classic (`⌥⌘`)**, and **Clear All** presets.
- **Complete Layout Action Catalog:** Halves, quarters, thirds, two-thirds, fourths, three-fourths, sixths, eighths, ninths, twelfths, sixteenths, maximize, almost maximize, center, restore, resize steps, display 1–9 transfers, tile/cascade/stack, and **Todo Mode** pinned sidebar.
- **Drag-to-Snap & Liquid Glass Footprint Preview:** Passive titlebar drag-to-snap with 11 compound zones, unsnap-restore, snap-before-edge margin, haptics, and exterior cutout shadow — works smoothly on third-party windows and SideClick's own window.
- **Interactive Simulators & Helpers:** Built-in **Live Layout Simulator** and **Drag-to-Snap Simulator**, repeat-command cycling, window gaps with `skipTopGap`, **Layout Helper**, **Stack Badge**, double-click titlebar / green zoom maximize, Stage Manager clearance, and per-app ignore list.

### 5. Cmd+Tab — Multi-Window Switcher
- **5 Modern Layouts:** **Thumbnails**, **Stage** (hero + filmstrip), **List + Preview**, **App Icons**, and **Titles** — all with smooth Reduce-Motion-aware transitions and multi-display mirrors.
- **3-Way Native macOS ⌘Tab Mode:** Keep macOS default, add a live window strip above/below it (**Enhance**), or replace it with SideClick (**Replace**). Automatically selects native mode when you turn on the master Cmd+Tab switch.
- **Fast Search (Pinyin, Turkish & Initials):** Instant live filtering across titles and app names, including CJK Pinyin & initials (`CFStringTransform`), Turkish-safe folding, and multi-word queries.
- **Opt-In Browser Tab Search:** Search background tabs locally in Safari, Chrome, Brave, Edge, Vivaldi, Arc, Dia, Helium, Opera, plus strictly validated custom Chromium identifiers.
- **Performance & Polish:** Dock unread badges, file drag-and-drop to open, live thumbnail refresh, scoped List-mode captures (selected + ±2 neighbors), instant cancellation on dismiss, memory-pressure cache eviction, sleep/lock wipe, adjustable List panel width (`75%–160%`), and Chrome `⌘F` auxiliary bar filtering.

### 6. Preview — Dock Previews & Widgets
- **Live Dock Hover Previews:** Bottom/Left/Right Dock edge detection, hover delay, safe-corridor triangle, **Cards / Compact List / Auto** modes, configurable traffic-light buttons, middle-click close, and right-click context menu.
- **True Dock-Style Reopen:** Clicking a windowless or uncaptured background preview performs `NSWorkspace.shared.openApplication` + `unhide()` (with optional `⌘N` fallback) and skips blank uniform frames.
- **Built-In Widgets:** **Folder Pop** (browse Dock folders safely with sort pills and iCloud dataless protection), **Media Controls** (Apple Music & Spotify + opt-in `lrclib.net` synced lyrics), and **Calendar Agenda** (opt-in EventKit with HTTPS meeting links).
- **Dock Utilities:** **Active App Dock Indicator** (Pill/Bar/Dot), Dock scroll actions, Quick Quit (`⌘`+Right-Click), **Modifier+Drag** window move/resize/snap (including SideClick's own window), and opt-in AppleScript automation (`SideClick.sdef`).

### 7. Automations — Gestures, Auto-Scroll & Macros
- **4-Way / 8-Way Directional Gestures:** Hold your button and flick past `25 pt` with a live frosted-glass **Compass HUD**, motion trail, click replay, wheel combos, and Spaces/Browser presets.
- **Auto-Scroll, Drag-to-Scroll & Smooth Spaces:** Smart tap vs. hold-drag middle-click Auto-Scroll, 360° Drag-to-Scroll, and Reduce-Motion-aware Spaces switching.
- **Async Multi-Step Macros:** Chain shortcuts, waits (`100–2000 ms`), app opens, typing, built-in actions, and Apple Shortcuts (`shortcuts://`, zero shell execution) — capped at 50 steps, anti-recursion, Secure Event Input safe, and `<= 50 ms` abort via `Esc` or Global Pause.

### 8. Focus & Shield — Window Focus, Menu Bar & Privacy Indicator
- **Auto-Focus (Hover-to-Focus):** Activate and optionally raise background windows **On Scroll Only** or **When Cursor Hovers** (`150–1000 ms`), ignoring Dock, Menu Bar, Spotlight, menus, and fullscreen apps/games.
- **Menu Bar Hover Reveal:** Keep your Menu Bar clean and reveal items when hovering over it — clean ON/OFF toggle restoring macOS default cleanly.
- **Per-App Exceptions:** Blacklist or Whitelist apps per rule with effortless deletion.
- **Protection Indicator Shield (Opt-In, OFF by Default):** On macOS 27.3+, choose *None*, *Menu Bar Icon*, or *Live Activity* with scoped per-file `NSOpenPanel` access (zero Full Disk Access) and 1-click **Restore macOS Defaults**.

### 9. Text Bar — Contextual Selected-Text Actions
- **Liquid Glass Floating Bar:** Appears right next to selected text via mouse or keyboard shortcut — completely local by default.
- **Auto Suggestions:** Inline chips for **Color Preview**, **Spelling**, **Units**, **Currency**, **Convert Time**, **Word Count**, and **Character Count**.
- **Custom Order & Actions:** Reorder actions, insert dividers, pick your default search engine (Google, Perplexity, DuckDuckGo, YouTube), adjust glass transparency and font size, and optionally connect your own AI provider key (**strictly opt-in, OFF by default**).

### 10. System Tools — Telemetry, Quick Controls & Cleanup
- **Live Mac Telemetry:** Real-time Memory, CPU, Disk Free, and Clearable space cards.
- **1-Click Quick Controls:** **Keep Awake**, **Hide Dock**, **Hide Menu Bar**, **Hide Desktop Items**, local **Mirror** camera preview, and screen **Flashlight**.
- **Memory & Safe Cleanup:** Per-app memory list with instant Quit and safe cleanup for Xcode Build Files, Package Downloads, and App Caches (symlink/root-boundary guarded).

### 11. Settings, Motion & Backups
- **Studio v2.0 Aesthetics:** Auto / Light / Dark window surfaces, 8 accent colors (default Studio Violet), 8 languages, Frosted Glass Mini OSD HUD, Global Pause Hotkey (`⌃⌥⌘P`), **Live Monitor**, `SMAppService` Launch at Login, and **`sideclick://settings`** deep link (shown automatically when hiding the menu bar icon).
- **Safe `.sideclick.json` Backups:** Full or selective export/import that resets all sensitive opt-in flags on import, never includes clipboard/downloads history, and protects against corrupted configs.

---

## Community, Issues & Pull Requests

Community feedback shapes SideClick directly.

- **Bug Reports & Feature Requests:** Open an issue at [github.com/koraymers/SideClick/issues](https://github.com/koraymers/SideClick/issues).
- **Pull Requests:** Contributions are always welcome at [github.com/koraymers/SideClick/pulls](https://github.com/koraymers/SideClick/pulls).
- **1-Week Review Pledge:** Every bug report, feature request, or Pull Request is **reviewed within 1 week at the latest**. If a requested feature fits SideClick's local-first, privacy-first philosophy, it gets prioritized and shipped.

---

## Installation

### Direct DMG Installer (Recommended)

1. Download the latest `SideClick-2.3.0.dmg` (and optional `.sha256`) from [GitHub Releases](https://github.com/koraymers/SideClick/releases/latest).
2. Open the DMG and drag **SideClick.app** into **Applications**.
3. If macOS Gatekeeper prompts on first launch (ad-hoc signed open-source build), run once:
   ```bash
   xattr -dr com.apple.quarantine "/Applications/SideClick.app"
   ```
4. Launch **SideClick** — the calm onboarding walks through minimum permissions, and you can reopen Settings anytime via **SideClick.app** or `sideclick://settings`.

### Homebrew Cask

```bash
brew install --cask --no-quarantine koraymers/tap/sideclick
```

To update later:

```bash
brew upgrade --cask sideclick
```

> For detailed release notes across every version, see [CHANGELOG.md](CHANGELOG.md).

---

## Languages

SideClick automatically matches your macOS system language (falling back to English for other locales), or can be switched in **Settings → Language**:

| Language | Code | Status |
|---|---|---|
| English | `en` | Full |
| Türkçe | `tr` | Full |
| Español | `es` | Full |
| 简体中文 | `zh-Hans` | Full |
| Deutsch | `de` | Full |
| Français | `fr` | Full |
| Italiano | `it` | Full |
| Русский | `ru` | Full |

---

## Build from Source & Tests

Requires **macOS 13+** (Apple Silicon `arm64`) and **Swift 6+**.

```bash
# 1. Run Swift Testing unit suite (246 tests in 33 suites)
swift test --disable-sandbox

# 2. Run SideClickVerify suite (237 checks)
swift run --disable-sandbox SideClickVerify

# 3. Build & ad-hoc sign dist/SideClick.app
chmod +x Scripts/*.sh
VERSION=2.3.0 BUILD_NUMBER=34 ./Scripts/build_app.sh

# 4. Create drag-and-drop installer dist/SideClick-2.3.0.dmg + SHA-256
VERSION=2.3.0 ./Scripts/create_dmg.sh
```

---

## Support & Contact

Built by **Koray Mersinli**.

- **Feedback & Bug Reports:** [GitHub Issues](https://github.com/koraymers/SideClick/issues) & [Pull Requests](https://github.com/koraymers/SideClick/pulls)
- **Website:** [sideclick.pages.dev](https://sideclick.pages.dev)
- **Support Development (Non-Profit):** [Buy Me a Coffee](https://buymeacoffee.com/koraymers) — helps cover the AI and tooling costs behind keeping SideClick free and open-source.

## License

MIT License — see [LICENSE](LICENSE) for details.
