<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/brand/SideClick-banner-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/brand/SideClick-banner-light.png">
  <img alt="SideClick — macOS Native Productivity Studio" src="docs/brand/SideClick-banner-dark.png" width="520">
</picture>

# SideClick

**Privacy-First Native macOS Mouse Remapper, Radial App Wheel & Smooth Scrolling Studio**

[![macOS](https://img.shields.io/badge/macOS-13.0%2B-000000?logo=apple&logoColor=white)](https://github.com/koraymers/SideClick/releases/latest)
[![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-arm64-6D4AFF?logo=apple&logoColor=white)](https://github.com/koraymers/SideClick/releases/latest)
[![Swift](https://img.shields.io/badge/Swift-6-FA7343?logo=swift&logoColor=white)](https://swift.org)
[![License: MIT](https://img.shields.io/badge/License-MIT-10B981.svg)](LICENSE)
[![Languages](https://img.shields.io/badge/Languages-8%20(EN%20%7C%20TR%20%7C%20ES%20%7C%20%E7%AE%80%E4%B8%AD%20%7C%20DE%20%7C%20FR%20%7C%20IT%20%7C%20RU)-3B82F6)](#languages)
[![Privacy](https://img.shields.io/badge/Privacy--First-100%25%20Local%20%E2%80%A2%20Zero%20AI-8B6EFF)](#privacy-first-architecture)

Reclaim every extra button on your external mouse, launch apps, folders, and workflows from a responsive frosted-glass **App Wheel**, snap and tile windows in **Window Manager**, dial in Trackpad-smooth 120 Hz scrolling, and automate your desk with directional gestures and macros — all inside a calm, WCAG 2.1 AA **Studio v2.0** interface for both Light and Dark Mode.

**100% Local Processing • Zero Silent AI • Zero Telemetry • Least-Privilege Permissions**

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/koraymers)

<br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/01_buttons_hero_dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/screenshots/01_buttons_hero_light.png">
  <img alt="SideClick Studio v2.0 — Buttons & Sculpted Mouse Hero" src="docs/screenshots/01_buttons_hero_dark.png" width="860">
</picture>

</div>

---

## Privacy-First Architecture

SideClick was designed from day one to earn the trust required by a macOS input utility. You should never have to trade away your privacy, keystrokes, or system permissions just to remap a mouse button.

- **100% Local Processing:** Every mouse remapping, scroll physics calculation, directional gesture, macro step, App Wheel launch, and configuration stays strictly on your Mac. There is **zero telemetry**, **zero analytics**, **zero user accounts**, and **zero cloud sync**.
- **Zero Silent or Background AI:** SideClick **never** runs AI in the background without your knowledge or permission. There are no hidden LLM calls, no background assistants, and no keystrokes, screenshots, clipboard text, or activity ever sent to an AI service.
- **Least-Privilege Permissions (Only What You Actually Use):** SideClick never requests Full Disk Access or broad, unrelated permissions. Every macOS permission is tied directly to an opt-in feature:
  - **Accessibility (Minimum Scope):** Requested only for external mouse button remapping and smooth scrolling. Supports macOS's minimum-scope **Choose Apps** restriction.
  - **Zero-TCC Hardware Detection:** External mouse discovery and extra button-count detection use IORegistry / IOHID without triggering extra permission prompts.
  - **Just-in-Time Opt-In Permissions:**
    - `~/Downloads` access is requested **only** if you turn on the **Recent Downloads** ring in App Wheel.
    - Scoped per-file `NSOpenPanel` selection (never Full Disk Access) is requested **only** if you turn on **Protection Indicator Shield** (strictly OFF by default, zero subprocesses while off).
    - **Clipboard History** and **Auto-Paste** default **OFF** on fresh installs, upgrades, and imports. While enabled, items stay strictly in **RAM only** (never written to disk, wiped on sleep/screen lock), password-manager content is filtered automatically, and Auto-Paste verifies both the destination PID/window and `!IsSecureEventInputEnabled()` before sending `⌘V`.
- **Transparent, Minimal Network Policy:** SideClick never transmits user data in the background. The sole optional outbound request is checking GitHub Releases (`GET https://api.github.com/repos/koraymers/SideClick/releases/latest`) for newer app versions — fully opt-out in **Settings → Updates**, and automatically skipped when disabled or managed via Homebrew.
- **Secure Event Input & Primary Click Safety:** SideClick never subscribes to `keyDown` in its permanent event tap, tears down temporary shortcut-capture listeners immediately on cancel/blur/timeout, skips macro typing/shortcuts during macOS Secure Event Input (password fields), and **never** intercepts primary Left (`0`) or Right (`1`) mouse clicks.

For complete security invariants and surface analysis, see [THREAT-MODEL.md](THREAT-MODEL.md) and [SECURITY_AUDIT.md](SECURITY_AUDIT.md).

---

## Studio v2.0 Screenshots — Light & Dark

Every screenshot below is captured live from **SideClick v2.0.0 (Build 26)** and automatically adapts to your GitHub Light or Dark theme.

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/01_buttons_hero_light.png" alt="SideClick Studio v2.0 Light Mode"><br>
      <sub><b>Light Mode</b> — crisp neutral studio canvas &amp; Studio Violet accents</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/01_buttons_hero_dark.png" alt="SideClick Studio v2.0 Dark Mode"><br>
      <sub><b>Dark Mode</b> — matte obsidian surfaces with WCAG 2.1 AA contrast</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/01_buttons_hero_dark.png">
        <source media="(prefers-color-scheme: light)" srcset="docs/screenshots/01_buttons_hero_light.png">
        <img src="docs/screenshots/01_buttons_hero_dark.png" alt="Buttons &amp; Sculpted Mouse Hero">
      </picture><br>
      <sub><b>1. Buttons &amp; Sculpted Mouse Hero</b> — floating callouts &amp; live hardware detection</sub>
    </td>
    <td align="center" width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/02_buttons_popover_dark.png">
        <source media="(prefers-color-scheme: light)" srcset="docs/screenshots/02_buttons_popover_light.png">
        <img src="docs/screenshots/02_buttons_popover_dark.png" alt="Inline Customize Popover">
      </picture><br>
      <sub><b>2. Inline Customize Popover</b> — direct radio binding right next to the button</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/03_buttons_drawer_dark.png">
        <source media="(prefers-color-scheme: light)" srcset="docs/screenshots/03_buttons_drawer_light.png">
        <img src="docs/screenshots/03_buttons_drawer_dark.png" alt="Slide-In App Picker Drawer">
      </picture><br>
      <sub><b>3. Slide-In App Picker Drawer</b> — per-app profiles with <code>App &gt; Device &gt; Global</code> precedence</sub>
    </td>
    <td align="center" width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/04_point_and_scroll_dark.png">
        <source media="(prefers-color-scheme: light)" srcset="docs/screenshots/04_point_and_scroll_light.png">
        <img src="docs/screenshots/04_point_and_scroll_dark.png" alt="Point &amp; Scroll Workspace">
      </picture><br>
      <sub><b>4. Point &amp; Scroll</b> — two-column physics, tickless sliders &amp; inline Live Scroll Test</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/05_app_wheel_dark.png">
        <source media="(prefers-color-scheme: light)" srcset="docs/screenshots/05_app_wheel_light.png">
        <img src="docs/screenshots/05_app_wheel_dark.png" alt="App Wheel Radial Launcher">
      </picture><br>
      <sub><b>5. App Wheel</b> — interactive donut preview, grouped controls &amp; Test Wheel</sub>
    </td>
    <td align="center" width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/06_automations_dark.png">
        <source media="(prefers-color-scheme: light)" srcset="docs/screenshots/06_automations_light.png">
        <img src="docs/screenshots/06_automations_dark.png" alt="Automations — Gestures &amp; Macros">
      </picture><br>
      <sub><b>6. Automations</b> — directional Gestures cross-pad &amp; multi-step Macros</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/07_focus_and_shield_dark.png">
        <source media="(prefers-color-scheme: light)" srcset="docs/screenshots/07_focus_and_shield_light.png">
        <img src="docs/screenshots/07_focus_and_shield_dark.png" alt="Focus &amp; Shield Workspace">
      </picture><br>
      <sub><b>7. Focus &amp; Shield</b> — Hover-to-Focus, deletable exceptions &amp; indicator shield tiles</sub>
    </td>
    <td align="center" width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/08_settings_dark.png">
        <source media="(prefers-color-scheme: light)" srcset="docs/screenshots/08_settings_light.png">
        <img src="docs/screenshots/08_settings_dark.png" alt="Settings Workspace">
      </picture><br>
      <sub><b>8. Settings</b> — appearance, 8 accent swatches, connected mice &amp; permissions</sub>
    </td>
  </tr>
  <tr>
    <td align="center" colspan="2">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/09_onboarding_dark.png">
        <source media="(prefers-color-scheme: light)" srcset="docs/screenshots/09_onboarding_light.png">
        <img src="docs/screenshots/09_onboarding_dark.png" alt="Calm 3-Step Studio Onboarding" width="66%">
      </picture><br>
      <sub><b>9. Calm 3-Step Studio Onboarding</b> — pick your feel, grant minimum permission, and test live</sub>
    </td>
  </tr>
</table>

---

## Installation

### Direct DMG Installer (Recommended for v2.0.0)

1. Download the latest `SideClick-2.0.0.dmg` (and optional `SideClick-2.0.0.dmg.sha256`) from [GitHub Releases](https://github.com/koraymers/SideClick/releases/latest).
2. Open the DMG and drag **SideClick.app** into **Applications**.
3. If macOS Gatekeeper prompts on first launch (ad-hoc signed open-source build), run once:
   ```bash
   xattr -dr com.apple.quarantine "/Applications/SideClick.app"
   ```
4. Launch **SideClick** — the calm 3-step onboarding guides you through minimum macOS permissions and skips automatically once granted. Closing the window keeps SideClick running quietly in the Menu Bar.

### Homebrew Cask

```bash
brew install --cask --no-quarantine koraymers/tap/sideclick
```

To update later:

```bash
brew upgrade --cask sideclick
```

> **Note:** For release notes across every version, see [CHANGELOG.md](CHANGELOG.md).

---

## Features

SideClick v2.0 organizes every capability into **6 calm Studio workspaces**, keeping everyday controls clear while tucking power-user tuning behind clean disclosures.

### 1. Buttons — Ergonomic Mouse Hero & Per-App Profiles
- **Automatic Hardware Detection (Zero-TCC):** Detects connected external mice and their real extra button count via IORegistry / IOHID — no extra permission prompt required. Displays a Logitech badge when a Logitech mouse is connected and a clean no-mouse state when none is attached.
- **Sculpted Mouse Hero & Floating Callouts:** Interactive vector-shaded mouse preview tailored for Light and Dark Mode, with floating callout cards pointing straight to each physical button (`M3`, `M4`, `M5`, and extra buttons `5–31`). Left (`0`) and Right (`1`) clicks are always protected.
- **Inline Customize Popover:** Click any callout or hotspot ring to open a direct radio popover right beside the button — no deep modal maze required.
- **Click-Type Slots:** Bind separate actions for **Single Click**, **Double Click**, and **Hold** on supported buttons, with zero added single-click latency when Double Click is unassigned.
- **50+ Built-In macOS Actions (8 Categories):**
  - *Navigation:* Back, Forward, Browser Middle Click (Open Link in New Tab), New/Close/Reopen Tab, Reload, Next/Previous Tab, Find in Page.
  - *Editing & Clipboard:* Copy, Paste, Cut, Undo, Redo, Select All, Save, Line Start (`⌘←`), Line End (`⌘→`).
  - *Desktop & Windows:* Mission Control, App Exposé, Show Desktop, Launchpad, Left/Right Space, Switch App, Minimize, Full Screen, Hide App.
  - *Zoom:* Smart Zoom, Zoom In, Zoom Out, Actual Size.
  - *Media, Volume & Brightness:* Play/Pause, Next/Previous Track, Volume Up/Down/Mute, Screen & Keyboard Brightness Up/Down.
  - *System & Tools:* Spotlight, Screenshot Selection/Toolbar, Lock Screen, Emoji Picker, Force Quit.
  - *Mouse Macros:* Double Left Click, Send Middle Click.
  - *SideClick Control:* Open App Wheel, Toggle Smooth Scrolling, Toggle Reverse Scrolling, Open Mouse Test.
- **Full International Keyboard & F1–F20 Capture:** Bind any ANSI/ISO/international shortcut, F1–F20 key, or Mac top-row media key with automatic listener cleanup on blur, Escape, timeout, or Secure Event Input.
- **Slide-In App Picker Drawer & Starter Templates:** Open the 320 pt drawer to assign per-app overrides with `App > Device > Global` precedence, inherit Global rules, or explicitly disable a button inside one app. Includes **8 starter templates** (*Chrome*, *Safari*, *Arc*, *Figma*, *VS Code*, *Xcode*, *Finder*, *Video Editors*).
- **Conflict Guard & Optional Logitech Support:** Prevents silent duplicate active button mappings with explicit Replace/Cancel confirmation. Includes an isolated, default-OFF Logitech module for thumb wheel, gesture button routing, wake restore, and Bluetooth multi-device support.

### 2. Point & Scroll — External Mouse Physics & Precision
- **Leaves Trackpad & Magic Mouse Untouched:** Cleanly separates discrete external mouse wheels from built-in Mac Trackpads and Apple Magic Mice, with per-device vertical/horizontal direction toggles.
- **120 Hz ProMotion Inertia Physics:** Fine-tune `Step`, `Speed`, and `Duration` with smooth, tickless sliders and zero idle CPU usage. Choose **Quick Presets** (*iPhone Feel*, *Default Balanced*, *Trackpad Smooth*, *Fast & Crisp*, *Classic Raw*) or **Custom**.
- **Pointer Precision & Sniper Mode:** Switch between *Mac Default*, *Like Windows*, and *Precision* pointer presets for external mice only, plus **Hold-to-Slow Sniper Mode** (30–70% slowdown, default 40%). Original macOS pointer settings are automatically restored on Pause or Quit.
- **Independent Axis & Scroll Modifiers:** Reverse vertical/horizontal axes, block horizontal drift, or hold `⇧ Shift` (vertical → horizontal), `⌥ Option` (Dash speed boost), or `⌃ Control` (raw discrete scroll bypass).
- **8 Opt-In Advanced Scroll Filters:** Precision scroll modifier, end-of-page bounce, instant glide stop, Remote Desktop/VM double-reversal guard, automated scroll filter, sticky scroll modifiers, `⌘ + scroll` pinch zoom, and erratic reverse-pulse filtering.
- **Tilt & Screen-Edge Scroll:** Map horizontal/tilt wheel actions and scroll along screen edges or the Menu Bar for volume and brightness (automatically disabled in fullscreen apps).
- **Inline Live Scroll Test:** Watch raw wheel input vs. smoothed output right inside **Point & Scroll** without jumping to another screen.

### 3. App Wheel — Radial Launcher & Dynamic Rings
- **Flexible Triggers & Placement:** Hold `Fn (🌐)`, double-press `Fn`, press a custom keyboard shortcut, or click **Middle Click (M3)** / any bound mouse button to summon a frosted-glass wheel right under your cursor or centered on screen.
- **Interactive Donut Preview & Customization:** Preview and arrange your wheel live inside Settings, adjust icon/wheel size (*Tiny → XLarge*), toggle fade-in animation speed (*Fast / Medium / Slow*), dial in Force Touch haptic feedback (*Light / Medium / Strong* + slider), flick selection tolerance, and `A–Z` / Arrow / `⌘H` keyboard navigation.
- **App Wheel 2.0 Slices & Sub-Wheels:** Mix `.app` bundles, folders, files, built-in actions, Macros, Apple Shortcuts (`shortcuts://`), validated `https://` web links, and up to **2-level nested Group sub-wheels**. Supports per-app palettes and Launchy-compatible JSON import/export (hardened against `file://` path traversal).
- **Tab-Switched Dynamic Rings (Privacy-Safe Opt-In):**
  - **Custom Palette** & **Running Apps** (active immediately).
  - **Clipboard History Ring (Opt-In, OFF by default):** Holds up to 8 plain-text entries in RAM only while App Wheel is enabled, skips password-manager types, clears on sleep/screen lock, and verifies target PID/window + Secure Event Input before optional Auto-Paste (`⌘V`).
  - **Recent Downloads Ring (Opt-In, OFF by default):** Watches `~/Downloads` only after you grant permission — click to open, `⌥+Click` to reveal in Finder, or drag straight into another app.

### 4. Automations — Directional Gestures, Auto-Scroll & Macros
- **4-Way / 8-Way Directional Gestures:** Hold your chosen button and flick in any direction (`25 pt` deadzone) with a Studio Violet `HOLD` pill, four floating direction cards via inline popovers, click replay, wheel combos, Spaces/Browser presets, and a non-activating frosted-glass **Compass HUD**.
- **Auto-Scroll, Drag-to-Scroll & Smooth Spaces:** Windows-style middle-click Auto-Scroll (smart tap vs. hold-drag split), 360° Drag-to-Scroll, and Smooth Spaces Switching that honors Reduce Motion.
- **Async Multi-Step Macros:** Chain **Send Shortcut**, **Wait (`100–2000 ms`)**, **Open/Focus App**, **Type Text**, **Built-in Action**, and **Apple Shortcut** (`shortcuts://` URL, zero shell execution). Enforces a 50-step cap, anti-recursion, Secure Event Input protection, starter templates, and `<= 50 ms` abort via `Esc` or Global Pause.

### 5. Focus & Shield — Hover-to-Focus, Exceptions & Protection Indicator Shield
- **Hover-to-Focus (Auto-Raise):** Automatically activate background windows under your cursor **On Scroll Only** or **When Cursor Hovers** (`150–1000 ms` delay) using multi-app AX activation. Automatically ignores Dock, Menu Bar, Notification Center, Spotlight, open context menus, and fullscreen apps/games.
- **Per-App Exceptions:** Blacklist or Whitelist apps (VS Code, Terminal, Figma, games) for smoothing, reversing, remapping, or custom physics — with clear inline and context-menu deletion.
- **Protection Indicator Shield (Opt-In, OFF by Default):** On macOS 27.3+, choose *None*, *Menu Bar Icon*, or *Live Activity* with three visual preview tiles, *All Apps / Untrusted Apps* scope, Trusted Apps manager, scoped per-file `NSOpenPanel` access (zero Full Disk Access), and one-click **Restore macOS Defaults**. When disabled, SideClick spawns zero subprocesses and touches zero system preferences.

### 6. Studio v2.0 Design, Motion, Resilience & Backups
- **WCAG 2.1 AA Light & Dark Themes:** Clean 212 pt flat sidebar rail, `Auto | Light | Dark` appearance switch, bottom device status pill + global Pause toggle, and **8 accent colors** defaulting to **Studio Violet** (`#6D4AFF` Light / `#8B6EFF` Dark).
- **Phase 2 Motion System:** Named `SideClickTokens.Motion` timing and spring curves (macOS 13+ safe) driving subtle 120–160 ms ease-out transitions across the OSD HUD, Gesture Compass HUD, and App Wheel overlays — with full **Reduce Motion** and **Reduce Transparency** fallbacks.
- **Self-Healing Reliability & Quick Controls:** Automatic `CGEventTap` recovery across timeouts, user-input disables, and sleep/wake cycles; ProMotion 60–120 Hz adaptation; Global Pause Hotkey (`⌃⌥⌘P`) via Carbon HotKeys; non-activating Mini OSD HUD; and `SMAppService` Launch at Login with moved-bundle re-registration.
- **Safe `.sideclick.json` Backups:** Export/import versioned Full or Selective backups (*Full Settings*, *Per-App Profiles*, *Gestures*, *Macros*). Clipboard and downloads history are **never** included, and high-impact actions (*Force Quit*, *Lock Screen*, *Type Text*) require explicit confirmation before applying. Corrupted configs are safely preserved as `config.corrupt.<timestamp>.json`.

---

## Languages

SideClick automatically matches your macOS system language (falling back to English for other locales), or can be changed manually in **Settings → Language**:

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

Requires **macOS 13+** (Apple Silicon `arm64`) and **Swift 6+** (Xcode Command Line Tools are sufficient).

```bash
# 1. Run the verification suite (206 checks, works without full Xcode)
swift run SideClickVerify

# 2. Build & ad-hoc sign dist/SideClick.app (Hardened Runtime enabled)
chmod +x Scripts/*.sh
VERSION=2.0.0 BUILD=26 ./Scripts/build_app.sh

# 3. Create drag-and-drop installer dist/SideClick-2.0.0.dmg + SHA-256
VERSION=2.0.0 ./Scripts/create_dmg.sh
```

---

## Support & Contact

Built by **Koray Mersinli**.

- **Email / Feedback:** [koray.mers@outlook.com](mailto:koray.mers@outlook.com) *(or via **Settings → About & Contact** inside the app)*
- **Support Development:** [Buy Me a Coffee](https://buymeacoffee.com/koraymers)

## License

MIT License — see [LICENSE](LICENSE) for details.
