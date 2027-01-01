# Changelog

All notable changes to **SideClick** are documented in this file.

## [2.3.0] - 2026-12-27

### Added
- **Window Manager (`Pencere Yöneticisi`, Clean-Room Native MIT, Off by Default):**
  - New **Window Manager** (`Pencere Yöneticisi`) Studio v2.0 workspace placed directly above **Cmd+Tab** in the left sidebar.
  - **Default Off & Empty Shortcuts:** Starts disabled (`isEnabled = false`) with zero pre-bound shortcuts (`[:]`) so nothing intercepts existing keys until you opt in. Includes 1-click **Standard (`⌃⌥`)**, **Classic (`⌥⌘`)**, and **Clear All** presets.
  - **Full Action Catalog & Carbon Global Hotkeys:** Halves, quarters, thirds, two-thirds, fourths, three-fourths, sixths, eighths, ninths, twelfths, sixteenths, maximize, almost maximize, maximize height, center, center prominently, restore, larger/smaller, directional moves, width/height steps, halve/double axes, display 1–9 transfers, next/previous display, tile all/active app/rows/columns, cascade, reverse all, stack all, cycle stacked windows, and Todo sidebar lanes — all registered via Carbon `RegisterEventHotKey` (zero continuous keyboard tap).
  - **Drag-to-Snap & Animated Liquid Glass Footprint Preview:** Passive titlebar drag-to-snap monitor with 11 compound snap zones, unsnap-restore, snap-before-edge margin, haptic feedback, exterior-cutout shadow layer, Liquid Glass / Frosted / Solid styles, opacity/border controls, and Reduce Motion / Reduce Transparency fallbacks. Coordinates cleanly with **Preview > Gestures & Snap** Modifier+Drag so drags never collide.
  - **Interactive Live Simulators:** Built-in **Live Layout Simulator** inside **Shortcuts** (visualizing gaps, split ratios, Todo lane, and repeat-size cycling) plus an **Interactive Drag-to-Snap Simulator** inside **Snap Areas** and a live desktop **Simulate Preview** button.
  - **Advanced Behavior Suite:** Repeat-command cycling with cooperative corner resize, window gaps with `skipTopGap`, fitted placement beside snapped anchor windows, double-click titlebar & green zoom button maximize, Todo Mode pinned sidebar, Layout Helper neighbor chooser (Accessibility icon + title always; optional live thumbnails only when Screen Recording is already granted), Stack Badge hover list, Stage Manager clearance, per-app ignore list, standalone JSON import/export (consent reset on import), and `SideClick` menu bar submenu + 12 mouse-assignable `SystemAction` presets.
  - **Schema v17 & 8-Language Localization:** Full localization across `tr`, `en`, `es`, `zh-Hans`, `de`, `fr`, `it`, and `ru`.
- **Cmd+Tab Switcher Enhancements & Defaults:**
  - 5 switcher layouts (**Thumbnails / Previews**, **Stage**, **List + Preview**, **App Icons**, **Titles**) with smooth Reduce-Motion-aware transitions, multi-display mirrors, Dock unread badges, file drag-and-drop to open, live thumbnail refresh, and opt-in local browser tab search (built-in Safari, Chrome, Brave, Edge, Vivaldi, Arc, Dia, Helium, Opera + validated custom Chromium identifiers).
  - Appearance subtab placed first with a compact miniature preview stage matching Window Manager; enabling the master **Cmd+Tab** switch automatically selects macOS Command+Tab mode when previously Off.
  - Updated out-of-the-box appearance defaults (Medium card size, App name labels, Truncate middle, 80 ms display delay, hover controls off, auto-compact off, Dock badges / live refresh / background pre-warm on, browser tab search off).
  - Scoped List-mode thumbnail capture (selected + ±2 neighbors), immediate cancellation on session dismiss, memory-pressure cache eviction, and sleep/lock cache wipe.
  - Pinyin & Pinyin-initials search for CJK titles via `CFStringTransform`, adjustable List panel width (`75%–160%`), macOS 27.3 Protection Override reassurance notice in Onboarding, and `sideclick://settings` URL scheme with hidden menu-bar icon hint.

### Fixed
- **SideClick Self-Window Support:** **Cmd+Tab**, **Preview**, and **Window Manager** (drag-to-snap, titlebar double-click, green zoom button, Modifier+Drag, and keyboard actions) now recognize and control SideClick's own standard main window safely on the main thread while continuing to ignore floating overlays.
- **Chrome Find-in-Page (`⌘F`) Duplicate Window:** Auxiliary Find bars and attached child dialogs are filtered out with minimum size checks and per-app window deduplication.
- **Dock Preview Reopen Action:** Clicking a windowless or uncaptured background preview performs a true macOS Dock-style reopen (`NSWorkspace.shared.openApplication` + `unhide()`, with optional `⌘N` fallback), filters blank uniform frames, and falls back to `NSWorkspace.icon(forFile:)` icons.

## [2.2.0] - 2026-12-26

### Added
- **Dock Preview Suite (`Preview` / `Önizleme`, Clean-Room Native, MIT, Strictly Off by Default):**
  - New **Preview** (`Önizleme`) Studio v2.0 workspace directly below **Cmd+Tab** in the left sidebar (shared Screen Recording permission and bounded thumbnail cache with **Cmd+Tab**; smooth compact-list / icon fallback when Screen Recording is not granted).
  - **Dock Icon Hover Live Window Previews:** Bottom/Left/Right Dock edge detection, hover delay, safe-corridor triangle with configurable dismiss buffer, Window Cards / Compact List / Auto modes, card sizes, traffic-light controls with contrast scrim, middle-click close (disabled for windowless apps), right-click context menu, hover peek, and per-app / title-substring filters.
  - **Folder Pop:** Hover Dock folders to browse contents with `Modified / Name / Size / Kind` sort pills, Open / Reveal in Finder / Copy Path menu, symlink-escape protection, bounded directory inspection, and iCloud dataless file download prevention (`setiopolicy_np`).
  - **Media Controls & Opt-In Synced Lyrics:** Local Apple Music and Spotify controls via `DistributedNotificationCenter` and static in-process AppleEvents (`if running then`), scrub bar, and strictly opt-in synced LRC lyrics drawer (`allowOnlineLyrics = false` by default; HTTPS-only `lrclib.net` with redirect guard, streaming size cap, and sleep/lock RAM wipe).
  - **Calendar Agenda Widget:** Lazy EventKit integration (macOS 13 & 14+; zero prompt until turned on) listing today's remaining events with an allowlisted HTTPS-only `Join` button (rejecting embedded userinfo and non-443 ports).
  - **Active App Dock Indicator:** Pill / Bar / Dot anchored to the magnification-safe resting Dock edge for Bottom/Left/Right Dock with instant hide on autohide and fullscreen apps.
  - **Dock Icon Gestures & Quick Quit:** Optional mouse/scroll-only tap (zero global `keyDown`/`keyUp`) for Dock scroll actions (`Hide / Show`, `Cycle windows`, `Adjust volume`) and Quick Quit (`⌘`+Right-Click quit, `⌘⌥`+Right-Click force quit) with own-PID protection.
  - **Window Move, Resize & Edge Snap:** Modifier + drag anywhere on a window with Halves & Quarters, Thirds, and Full Grid edge snap ghost overlay, throttled off-main AX updates, `Size → Position → Size` commit, and temporary `AXEnhancedUserInterface` handling for Electron/Chromium apps.
  - **Opt-In AppleScript / CLI Automation:** Bundled `Resources/SideClick.sdef` (`SideClick Suite`) with unmangled `@objc` `NSScriptCommand` handlers strictly gated on `automationEnabled = true` (default `false`).
  - **Schema v16 & Full 8-Language Localization:** Defaults strictly OFF across all new features, migrates v15 configs seamlessly, resets every opt-in privacy/network/destructive/automation flag on untrusted imports and full backup restores, and includes jargon-free `tr`, `en`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru` copy.
- **Cmd+Tab Window Switcher Enhancements:**
  - Upgraded native macOS `⌘Tab` integration to a **3-way mode**: **Off** | **Enhance macOS ⌘Tab** (floating live window preview strip above/below macOS's native `⌘Tab` bar with `0ms` app-to-app swap) | **Replace macOS ⌘Tab**.
  - Added configurable **Strip Position** (`Auto` / `Above` / `Below`), **Auto Compact List threshold** (`Off` or `3...12` windows), **Middle-click closes window** toggle, and native right-click context menu (`Focus`, `Minimize / Restore`, `Fullscreen`, `Hide / Show`, `Close`, `Quit`, Option-gated `Force Quit`) with `NSMenu` dismissal guards.
- **Cmd+Tab Window Switcher (Clean-Room Native, MIT, Zero Telemetry):**
  - New **Cmd+Tab** workspace directly below **App Wheel** in the left Studio v2.0 sidebar (strictly **Off by default**; zero third-party libraries and zero paywalls).
  - **Hybrid macOS Engine:** Uses public `NSWorkspace`, `AXUIElement`, `CGWindowListCopyWindowInfo`, and Carbon `RegisterEventHotKey` APIs plus a safe dynamic runtime bridge for multi-Space window discovery, desktop (`S1`, `S2`) badges, cross-Space focusing, and **opt-in** native `⌘Tab` replacement (automatically restored on pause, disable, quit, and app termination).
  - **Just-in-Time Screen Recording:** Works immediately with Accessibility + app icons; **Screen Recording** is requested only when live thumbnails or behind-HUD previews are enabled (with a **Continue Without Previews** skip option and zero `NSScreenCaptureUsageDescription` plist key).
  - **Full Feature Set:** 3 layouts (**Thumbnails**, **App Icons**, **Titles**), live HUD preview card, up to 5 customizable trigger slots (default `⌥Tab` and `⌥\`` with automatic `⇧` reverse cycling), per-slot filters (Apps, Spaces, Screens, Minimized, Hidden, Fullscreen, Windowless, Grouping, Ordering), live Turkish-safe fuzzy search (`S` / `/`), active-session keyboard controls (`Tab`, Arrows, optional Vim `H/J/K/L`, `W` close, `M` minimize, `H` hide, `F` fullscreen, `Q` quit, 2-stage `⎋`), mouse hover/click/scroll cycling, optional 3-/4-finger trackpad swipe with haptics, cursor-follow-focus, per-app exceptions (`InstalledApplicationScanner`), `SystemAction.openCmdTab` for mouse buttons, schema **v15** config with consent-resetting imports, and full **8-language** jargon-free localization.

### Fixed & Hardened
- Remediated all **Security & Privacy Audit** findings (`2 HIGH`, `5 MEDIUM`, `5 LOW`) and **UI / Accessibility / Motion Audit** findings (`6 HIGH`, `11 MEDIUM`, `6 LOW`): added `deinit` + `AXObserverRemoveNotification` cleanup, Folder Pop symlink-escape fix and iteration cap, `lrclib.net` streaming size cap + post-`await` opt-in re-check + authority/port validation, meeting URL userinfo/port hardening, own-PID guards and removed unsafe `windows.first` fallback in `CmdTabWindowActionExecutor`, scroll-throttle ordering fix, sleep/lock wipes for Media/Calendar/Popovers, `NSMenu` tracking guards, `ViewThatFits` overflow fallbacks across all 8 languages, WCAG contrast scrim on enhancement strip close buttons, VoiceOver labels/traits, `Increase Contrast` and `Reduce Transparency` live forwarding, and `NSScreen` safe guards.

## [2.1.2] - 2026-12-25

### Fixed
- **DMG Installer Background & Icon Layout:** Packaged `Resources/dmg-background.png` as a multi-resolution HiDPI TIFF (`660×412` @1x + `1320×824` @2x), targeted the mounted disk by exact POSIX path (`POSIX file ... as alias`) to prevent collisions with already-mounted DMGs, moved `.background` hiding after Finder writes `.DS_Store`, added `+32 MB` headroom to the staging image, aligned icon positions (`150, 192` and `486, 192`), removed silent `|| true` error suppression, and added automated `.DS_Store` verification.
- **Menu Bar Hover Reveal ON/OFF Switch Behavior:** Removed the extra **Restore Default** button, removed the legacy container write/delete calls and `MenuBarAgent` restart (`killall`), and simplified the toggle to run only `defaults write -g MenuBarShowMenuItemsOnHover -bool true` when turned on and `defaults delete -g MenuBarShowMenuItemsOnHover` when turned off — preventing the macOS Menu Bar from disappearing when disabling.

## [2.1.1] - 2026-12-25

### Added
- **Installed App Catalog in Add App Profile Drawer:** Automatically scans standard macOS app folders (`/Applications`, `/System/Applications`, `/System/Applications/Utilities`, `~/Applications`) off the main thread and merges them with currently running apps under clear **Running** and **Installed Apps** sections (no file picker; includes a localized note for opening custom-folder apps first).
- **Onboarding Skip Action & Direct System Permission Opening:** Added **Skip for Now** (`Şimdilik Geç`) on Onboarding, removed the forced launch redirect to Settings so the app opens on **Buttons**, and wired **Open Permissions** and permission rows directly to macOS **System & App Protection Override** with the floating guidance panel.
- **Auto-Detect Translation (`TextTranslationService`):** Clicking **Translate** (`Çevir`) inside the floating Text Bar submenu automatically detects the selected text's language on-device and translates directly into SideClick's current UI language via a 3-engine HTTPS waterfall (Google Translate `POST` → Google Clients5 `GET` → MyMemory `GET`) with zero AI token dependency, strict opt-in via **Allow Online Actions**, in-popup 1-click enable-and-translate / retry actions, and keyable/non-deactivating floating panels.

### Fixed
- **Menu Bar Hover Reveal Restore:** Turning off Menu Bar Hover Reveal now writes explicit `-bool false`, deletes the global preference key, clears any legacy container key, synchronizes preferences, and cleanly reloads `MenuBarAgent` so the macOS Menu Bar returns to normal immediately.
- **No Device Connected Label & Clickable Setup Needed Pills:** Replaced `"Setup Needed"` with `"No Device Connected"` (`Aygıt bağlı değil`) in the Connected Devices card when no mouse is attached, and made **Setup Needed** (`Kurulum Gerekli`) pills/rows clickable across the sidebar, Buttons banner, and Text Bar header to open macOS **System & App Protection Override** directly.
- **Text Bar Header Toggle & Sidebar Order:** Moved the Text Bar master enable switch directly next to the status pill in the workspace header (keeping **Allow Online Actions** in the Inspector), and placed **Text Bar** above **System Tools** in the left sidebar.
- **Full 8-Language Text Bar Catalog Localization:** Localized all 36 built-in Text Bar actions, all 5 default groups (`Format`, `AI`, `Language`, `Save`, `Tools`), and all 7 categories across English, Turkish, Spanish, Simplified Chinese, German, French, Italian, and Russian (preserving user-renamed group names), and fixed submenu panel mouse/deactivation flags so clicking submenu items never drops.
- **3-Tier Sidebar Device Status Card:** Rebuilt the sidebar status card into a 3-tier vertical layout (status label → mouse name → full-width Pause/Resume button) so Turkish (`Kurulum Gerekli`, `Duraklat`, `Duraklatıldı`, `Sürdür`) and all other 8 languages fit on a single line without wrapping or truncation.
- **UI Audit Fixes (17/17):** Fixed disabled primary button contrast in Light & Dark modes, removed truncation on Onboarding permission descriptions, excluded unbundled self-process from the running list, prevented contradictory `Setup Needed` + `Resume` state, expanded icon-only hit targets to `>= 28×28pt`, added `Esc` dismissal to the Action Customizer popover, and aligned `create_dmg.sh` to read version/build metadata directly from `Info.plist`.

## [2.1.0] - 2026-12-24

### Added
- **Text Bar Suite (Local-First + Opt-In BYOK AI):**
  - New **Text Bar** Studio v2.0 workspace with wallpaper-backed live Widget Preview, 7 Auto Suggestions (`Color Preview`, `Spelling`, `Units`, `Currency`, `Convert Time`, `Word Count`, `Character Count`), unified `Widget Order` (expandable groups, dividers, custom actions, AI Providers), and responsive Inspector controls.
  - **Selectable Web Search Engines (Default: Google):** Choose between **Google** (default), **Perplexity**, **DuckDuckGo**, **Bing**, **Brave Search**, **Kagi**, **Wikipedia**, and **YouTube** directly from the Text Bar Inspector.
  - **Floating Surfaces (5 Themes, Light/Dark & Reduce Transparency safe):** Floating Text Bar strip with hover submenus and aiming-triangle grace, `⌃⌥K` Quick Search panel (CJK IME safe), resizable Result Popup (`Result | Changes` diff, Stop button for async actions, editable text, `Ask AI` follow-up, `⇧⌘C` / `⇧⌘↩`), and Paste Widget (`Recent | Snippets | Queue` with Sequence Paste).
  - **On-Device & Privacy-First:** Passive mouse-only selection monitor (`!IsSecureEventInputEnabled()`, skips password fields, zero global `keyDown`), ephemeral Apple Vision OCR (`screencapture -i -x`), 5 safe custom action types (`AI Prompt`, `Open URL`, sandboxed `JavaScriptCore` with active loop termination, `Press Shortcut`, `Apple Shortcuts` — zero `/bin/sh` or `/bin/bash`), and Keychain-only BYOK AI credentials with zero silent cloud fallback.
- **System Tools & Menu Bar Quick Popover:**
  - Embedded System Tools workspace and 340 pt Menu Bar quick popover with live CPU/Memory telemetry, Keep Awake (`IOPMAssertion`), Dock/Menu Bar/Desktop toggles, local-only opt-in **Mirror** camera preview, **Flashlight** overlay, and symlink-safe idle cache cleanup.
- **Menu Bar Hover Reveal (Global Domain):**
  - Updated Focus & Shield Menu Bar Hover Reveal switch to use the macOS global preference domain (`-g`) with Just-in-Time scoped file access and generation-guarded state refresh.

### Fixed & Hardened
- Resolved all Code Review and Security Audit findings across PR #3, PR #4, and PR #5, including RFC 3986 URL encoding, host/scheme placeholder rejection, active JS timeout termination, Mirror surface ownership, safe `NSRunningApplication` termination (no raw PID `SIGTERM`), strict collection decoding with corrupt-config backups, and expanded `SideClickVerify` regression suite (**225+ checks passing**).

## [2.0.0] - 2026-12-22

### Added
- **Studio v2.0 UI/UX Redesign (Light & Dark, WCAG 2.1 AA):** Rebuilt the entire interface from scratch with zero `Form {}` views around 6 calm workspaces (**Buttons**, **Point & Scroll**, **App Wheel**, **Automations**, **Focus & Shield**, **Settings**) and a 212 pt flat sidebar rail featuring the bottom device status pill and global Pause toggle.
  - **Buttons:** Sculpted ergonomic mouse hero canvas with Light/Dark shading, floating callout cards, inline radio Customize Popover, and a 320 pt Slide-In App Picker Drawer.
  - **Point & Scroll:** Two-column layout pairing pointing and scrolling controls with tickless sliders, `Natural | Classic` segmented selector, inline Live Scroll Test, and collapsed Advanced section.
  - **App Wheel:** Interactive donut wheel preview paired with grouped controls, quick Test Wheel, and Reset Defaults.
  - **Automations:** `Gestures | Macros` segmented workspace featuring the Studio Violet `HOLD` pill, four floating direction cards via popover, and a clean macro list.
  - **Focus & Shield:** Stacked cards for Hover to Focus, deletable App Exceptions, and the Protection Indicator Shield with three visual preview tiles.
  - **Settings & Onboarding:** Appearance switcher (`Auto | Light | Dark`), 8 accent swatches defaulting to **Studio Violet** (`#6D4AFF` Light / `#8B6EFF` Dark), equal-height Connected Mice and Permissions cards, Startup & Diagnostics, and a calm 3-step studio Onboarding modal.
  - **8-Language Localization:** Added full Studio v2.0 workspace and control translations across English, Turkish, Spanish, Simplified Chinese, German, French, Italian, and Russian (`Strings+StudioV2.swift`).
- **Phase 2 Motion System:** Introduced named `SideClickTokens.Motion` timing and spring tokens (macOS 13+ compatible) with subtle 120–160 ms ease-out transitions across the OSD HUD, Gesture Compass HUD, and App Wheel overlays, honoring both **Reduce Motion** and **Reduce Transparency**.
- **Organic Utility App Icon:** Redesigned the application icon in `Resources/generate_icon.swift` with a matte obsidian-slate macOS superellipse squircle, soft-white sculpted mouse silhouette, and Studio Violet side buttons.

### Security & Quality
- **Security Hardening:** Hardened `LaunchyWheelCodec.swift` against `file://` NUL bytes and `..` path traversal, added a 256 KiB cap on streaming log line buffers in `ProtectionOverrideService.swift`, and updated `SECURITY_AUDIT.md` (8/8 checks passing).
- **Permissions & Verification:** Integrated `PermissionFlow` v3.1.0 & `SystemSettingsKit` and expanded the `SideClickVerify` regression suite to **206/206** passing checks.

---

## [1.2.0] - 2026-12-22

### Added
- **Indicator Shield Tab:** Added a new left-sidebar **Indicator Shield** tab (macOS 27.3+ Protection Override Live Activity & menu bar icon controller, strictly OFF by default) with a top-right master switch, conditional **Restore macOS Defaults** button (shown beneath the switch only while enabled), visual *None / Menu Bar Icon / Live Activity* thumbnail picker, *All Apps / Untrusted Apps* selector, automatic trust toggle, scoped per-file `NSOpenPanel` access (no Full Disk Access required), Trusted Apps manager with inline Delete/context menu, normalized client tracking, live AX menu bar verification with automatic refresh, zero background overhead while disabled, and full 8-language jargon-free localization.
- **Hardware Detection & Branding:** Added zero-TCC IORegistry external mouse and extra button count auto-detection, a clean no-mouse empty-state preview in Shortcuts, and a Logitech brand badge when a Logitech mouse is detected.

### Changed & Fixed
- **UI & Navigation Polish:** Moved the global Active/Paused toggle next to **SideClick** at the top of the left sidebar, removed the duplicate top-right **Settings** button across tabs, kept **Mouse Test** scoped to the Settings tab, and added clear inline/bordered/context-menu deletion for per-app and custom device profiles.
- **Hover-to-Focus Multi-App Switching:** Fixed repeated Hover-to-Focus switching across multiple applications using AX frontmost activation, 60 ms cursor polling, and popup-layer filtering.
- **8-Language Localization:** Translated **App Wheel** and related labels into Turkish, Spanish, Simplified Chinese, German, French, Italian, and Russian (keeping English as `App Wheel`) and fixed sidebar translations across all languages.

### Platform & Feature Suites
- **Phase 0 — Reliability, Least-Privilege Permissions & Onboarding:**
  - Central `PermissionCoordinator` with Accessibility-only first launch, Just-in-Time `~/Downloads` & Automation badges, bounded `<= 1 s` polling only while Permissions is open, and macOS Fn (🌐) key conflict detection with one-click Keyboard Settings deep link.
  - Self-healing `EventTapManager` recovery for `tapDisabledByTimeout` / `tapDisabledByUserInput` with plain-language menu bar "What happened?" alert, sleep/wake tap rebuild, ProMotion 60–120 Hz display-link refresh adaptation, and RAM clipboard wipe on screen lock/sleep.
  - `SMAppService` Launch at Login moved-bundle re-registration and Homebrew Cask update awareness with zero-network guarantee when auto-check is off.
  - Redesigned Onboarding with 3 feel cards (*Like Mac*, *Like Windows*, *Set up later*) and an embedded live Mouse Test area.
- **Phase 1 — Unified Rule Engine, Starter Templates, Actions & UI Quick Wins:**
  - Zero-I/O `AppRuleEngine` with per-app button profiles (`App > Global` precedence, Global inheritance, explicit `Disabled in this app` override), `config.corrupt.<timestamp>.json` backup on corrupted settings, and 8 external JSON starter templates (`Chrome`, `Safari`, `Arc`, `Figma`, `VS Code`, `Xcode`, `Finder`, `Video Editors`).
  - App Pills UI (`[Global] [App] [+ Starter Templates]`) in Shortcuts and `"Customize for [Frontmost App]…"` quick action in the menu bar.
  - New actions: `Line Start (⌘←)`, `Line End (⌘→)`, and native `Smart Zoom`, plus 3 click-type slots (`Single Click`, `Double Click`, `Hold`) with zero added single-click delay when Double-Click is empty.
  - Progressive disclosure `DisclosureGroup("Advanced")` with live `.monospacedDigit()` readouts in Scroll Settings and optional Menu Bar Right-Click Action (default OFF).
- **Phase 2 — Unified Gesture Engine, Auto-Scroll, Compass HUD & Pointer Precision:**
  - New **Gestures** tab with 4-way/8-way directional gesture recognizer (`25 pt` deadzone, click replay, wheel combos, Spaces & Browser presets), Windows-style middle-click Auto-Scroll with tap vs hold-drag conflict split, 360° Drag-to-Scroll, Smooth Spaces Switching (Reduce Motion safe), and non-activating frosted-glass Compass HUD overlay.
  - New **Pointer** tab with *Mac Default*, *Like Windows*, and *Precision* presets, external-mouse-only speed/acceleration control that restores system settings on Pause or Quit, and Precision / Sniper Mode (Hold, 30–70% slowdown, default 40%).
- **Phase 3 — Macros & App Wheel 2.0:**
  - New **Macros** tab with `Task`-based async `MacroExecutionEngine` (Send Shortcut, Wait `100–2000 ms`, Open/Focus App, Type Text, Built-in Action, Apple Shortcut via `shortcuts://` URL), 3+ starter templates, `Esc` / Global Pause `<= 50 ms` abort, `IsSecureEventInputEnabled()` protection, anti-recursion, and 50-step cap.
  - App Wheel 2.0 slice models (Built-in Action, Macro, Apple Shortcut, validated `https://` Web Links, max 2-level nested Group sub-wheels), per-app wheel palettes, Launchy JSON bridge, and inline Recent Downloads "Grant Permission" CTA.
- **Phase 4 — Device Profiles, Advanced Scrolling & Tilt / Screen-Edge Scroll:**
  - New **Devices** tab with zero-TCC `IOHIDDeviceWatcher`, `App > Device > Global` precedence, and per-device vertical/horizontal scroll direction toggles (including Built-in Trackpad & Apple Magic Mouse rows).
  - 8 opt-in Advanced Scroll Filters (Precision scroll modifier, End-of-page bounce, Instant glide stop, Remote Desktop/VM double-reversal guard, Automated scroll filter, Sticky scroll modifiers, `⌘ + scroll` pinch zoom, Erratic reverse-pulse filter), Horizontal/Tilt wheel actions, and Screen-Edge / Menu-Bar brightness & volume scrolling (auto-disabled in fullscreen).
- **Phase 5 — Optional Logitech Hardware Support, Secure `.sideclick.json` Backups & Security Audit:**
  - Isolated optional Logitech hardware support (default OFF, non-intrusive opt-in banner when a Logitech mouse is connected, thumb wheel & gesture button routing, wake restore, Bluetooth multi-device compatibility).
  - Versioned `.sideclick.json` Full & Selective Backup export/import (`Full Settings`, `Per-App Profiles`, `Gestures`, `Macros`) with dangerous-action confirmation dialog (*Force Quit*, *Lock Screen*, *Type Text*) and guaranteed exclusion of clipboard and downloads history.
  - Complete 8-language (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`) jargon-free localization audit, `SECURITY_AUDIT.md` (8/8 checks passing), updated `ARCHITECTURE.md` and `THREAT-MODEL.md`, and **203/203** passing `SideClickVerify` regression suite.

---

## [1.1.3] - 2026-12-15

### Changed
- **Simplified Mouse Shortcut Editor:** Removed the *Optional Modifier Keys* (⌘ ⇧ ⌥ ⌃) section from the mouse shortcut editor and updated the button detection hint in all 8 languages. Existing rules that already use modifiers (e.g. ⌘ + Middle Click presets) keep working and keep their modifiers when edited.
- **Cleanup:** Removed the unused `hasConflictingTrigger` helper and the unused `editorOptionalModifiers` localization key.

---

## [1.1.2] - 2026-12-14

### Security & Privacy
- **Opt-In Clipboard History & Auto-Paste:** Both Clipboard History and Auto-Paste (`⌘V`) now default to **off** on fresh install, upgrade, and config import (keeping consent local).
- **Lifecycle-Gated Clipboard Monitoring:** Clipboard and Recent Downloads watchers only run while opted-in, unpaused, post-onboarding, and App Wheel is enabled. Disabling clipboard history immediately clears retained entries and UI previews from memory.
- **Private Clipboard Baseline & Oversized Entry Accuracy:** Enabling or resuming clipboard history baselines `changeCount` without reading pre-existing clipboard contents, checks `changeCount` before reading text, and flags truncated entries (`> 65,536` chars) with exact retained length.
- **Verified Auto-Paste Target & Generic HUD:** Before sending `⌘V`, SideClick verifies that the intended app PID and topmost window ID are still active and `IsSecureEventInputEnabled()` is false; otherwise the item remains copied only. Clipboard HUD notifications no longer display text previews.
- **Privacy Documentation:** Updated `THREAT-MODEL.md` and `README.md` to accurately document the GitHub Releases update check and opt-in dynamic ring protections.

### Fixed & Improved
- **Duplicate Active Button Mappings:** Mapping editor now shows the conflicting active action (including the Middle Click App Wheel switch) and requires explicit Replace/Cancel confirmation; `ConfigStore.sanitize` deterministically disables duplicate active triggers.
- **Buttons 13–31 in Manual Picker:** Expanded the manual mouse button picker from `2–12` to `2–31` to match the underlying engine and Visual Mouse Map.
- **Continuous Scroll Monitor Label:** Updated continuous scroll device labels across all 8 languages from "Trackpad" to "Continuous scroll".
- **Build & Provenance:** Added optional Developer ID DMG signing/notarization hooks and commit SHA output to `Scripts/create_dmg.sh`.

---

## [1.1.1] - 2026-12-14

### Added
- **Custom Scroll Preset & Collapsible Physics:** Added a **Custom** card to Quick Scroll Presets in all 8 languages. Smoothness & Physics (Step, Speed, Duration) stays collapsed while a predefined preset is active and expands smoothly when **Custom** is selected.

### Changed
- **Menu Bar Cleanup:** Removed *Mouse Test…* and *Open App Wheel…* from the status bar right-click/dropdown menu for a cleaner menu.
- **Dead Code Removal:** Removed unused `MenuBarView.swift`, `menuBarIconName`, `promptForAccessibility()`, unused SwiftUI imports, and 16 unused `L10nKey` entries across all 8 language files.

---

## [1.1.0] - 2026-12-14

### Added
- **Hover-to-Focus (Auto-Raise):** New **Auto-Focus** tab in the sidebar with **On Scroll Only** (`onScroll`) and **When Cursor Hovers** (`onHover`, `150ms–1000ms` delay) modes, `AXUIElement` (`kAXRaiseAction`) window raising, automatic protection for Dock/Menu Bar/Notification Center/Spotlight/open context menus/fullscreen apps, per-app **Auto-Focus** toggle in Exceptions, and `Auto-Raise` live log entries in Mouse Scroll Test.
- **App Wheel Dynamic Rings:**
  - **Clipboard History Ring:** In-memory 8-item FIFO ring with automatic filtering for password managers (`TransientType`, `ConcealedType`, `AutoGeneratedType`), 500-char preview in the wheel center, and optional auto-paste (`⌘V`).
  - **Recent Downloads Ring:** Opt-in (off by default) `~/Downloads` watcher showing the latest 8 files, with click-to-open, `⌥+Click` to reveal in Finder, and native `NSDraggingSession` drag-and-drop out of wheel slices.
- **Unit Tests:** Expanded `SideClickVerify` suite to **156/156** passing tests.

---

## [1.0.4] - 2026-12-14

### Added
- **8-Language Localization:** Added **Italian (`Italiano`)** and **Russian (`Русский`)** alongside Turkish, English, Spanish, Simplified Chinese, German, and French.
- **GitHub Releases Update Checker:** Privacy-friendly update check in **Settings → Updates → Check for Updates** and optional automatic check on launch (with *Update* / *No, Later* modal or up-to-date confirmation).

### Fixed
- **Menu Bar Icon Visibility in Background Mode:** Fixed macOS ControlCenter `NSStatusItem VisibleCC` caching so the menu bar icon reliably appears next to the clock when running in `.accessory` background mode.
- **Menu Bar Visibility Picker:** Replaced the inverted toggle with an explicit **Show | Hide** segmented picker.

---

## [1.0.3] - 2026-12-13

### Added
- **App Wheel (Radial Launcher):** Frosted-glass radial launcher triggered by `Fn`, custom hotkey, or Middle Click (`M3`), supporting Custom Palette (up to 16 apps/folders/files), Running Apps, Launchy JSON import/export, Force Touch haptic feedback, and fade-in animation speed presets.
- **Native AppKit Menu Bar Controller:** Replaced SwiftUI `MenuBarExtra` to eliminate macOS 27 `AppGraph` CPU/memory hang.

---

## [1.0.2] - 2026-12-13

### Added
- **Interactive Visual Mouse Map** with live button glow.
- **Frosted Glass Mini OSD (HUD)** notifications.
- **Global Pause Hotkey** (`⌃⌥⌘P` default).
