# SideClick Autonomous Orchestrator Status

Baseline: `v1.1.3` (+ automatic HID mouse button detection, 161/161 tests)

## Phase 0 — Architecture, Reliability, Permissions & Onboarding
- [x] `US-0.0` (`Agent-QA`): Clean baseline + `ARCHITECTURE.md`
- [x] `US-0.1` (`Agent-Platform`): Accessibility-only startup + central `PermissionManager`
- [x] `US-0.2` (`Agent-Platform`): Just-in-Time permissions (`~/Downloads`, Automation) + live badges
- [x] `US-0.3` (`Agent-Platform`): Fn (🌐) conflict detection (`AppleFnUsageType`) + Keyboard Settings deep link
- [x] `US-0.4` (`Agent-Core`): Tap self-healing (`tapDisabledByTimeout` / `tapDisabledByUserInput`) + menu bar alert
- [x] `US-0.5` (`Agent-Core`): Sleep/wake & ProMotion 120 Hz display-link recovery
- [x] `US-0.6` (`Agent-Platform`): `SMAppService` launch verification & moved-bundle re-registration
- [x] `US-1.2` (`Agent-Platform`): EdDSA / Sparkle-compatible update channel & Homebrew update awareness (zero network when off)
- [x] `US-1.3` (`Agent-UI`): Onboarding "How should it feel?" (Like Mac / Like Windows / Set up later) + embedded Mouse Test

## Phase 1 — Unified Rule Engine, Quick Wins, Actions & Click Types
- [x] `US-2.1` (`Agent-Rules`): Unified `AppRuleEngine` + `schemaVersion` migration + corrupt config backup (`config.corrupt.<timestamp>.json`) + zero-I/O snapshot
- [x] `US-2.2` (`Agent-Rules`): Per-app button profiles with Global inheritance + explicit None override
- [x] `US-2.3` (`Agent-UI`): App Pills UI (`[Global] [App] [+ Add App]`) + dimmed inherited / accent overridden + Reset to Global (`↺`)
- [x] `US-2.4` (`Agent-UI`): Menu bar "Customize for [Frontmost App]…" quick action
- [x] `US-2.5` (`Agent-Rules`): External JSON starter templates (`Resources/Templates/`) for Chrome, Safari, Arc, Figma, VS Code, Xcode, Finder, Final Cut / Premiere
- [x] `US-3.1` (`Agent-UI`): Live `.monospacedDigit()` readouts on sliders under `DisclosureGroup("Advanced")`
- [x] `US-3.2` (`Agent-UI`): Optional menu bar icon right-click action (Global Pause / Reverse Scroll / Mouse Test, default OFF)
- [x] `US-3.3` (`Agent-Actions`): Media & audio actions (Play/Pause, Next/Prev Track, Volume Up/Down, Mute)
- [x] `US-3.4` (`Agent-Actions`): Line Start (`⌘←`) & Line End (`⌘→`) actions + conflict tests
- [x] `US-3.5` (`Agent-Actions`): Native macOS Smart Zoom action
- [x] `US-3.6` (`Agent-Actions`): 3 click-type slots per button (Click, Double-click, Hold) with zero single-click delay when Double-click empty

## Phase 2 — Unified Gesture Engine, Auto-Scroll & Pointer Precision
- [x] `US-4.1` (`Agent-Core`): Unified `GestureRecognizerEngine` (4/8-way + wheel combos, 25pt deadzone, click replay, Y-axis tests, E2 integration)
- [x] `US-4.2` (`Agent-UI`): Non-activating Compass HUD + optional motion trail overlay (`NSPanel`, Reduce Motion safe)
- [x] `US-4.3` (`Agent-Core`): Windows-style middle-click Auto-Scroll + gesture conflict split (tap = Auto-Scroll, hold-drag = Gesture)
- [x] `US-4.4` (`Agent-Core`): Optional smooth Spaces transition with safe discrete fallback
- [x] `US-4.5` (`Agent-Core`): Button + drag 360° inertial scrolling via 120 Hz physics engine
- [x] `US-5.1` (`Agent-Pointer`): Dedicated Pointer tab (Mac Default / Like Windows / Precision presets, speed/accel, restore on quit/pause)
- [x] `US-5.2` (`Agent-Pointer`): Precision / Sniper Mode (Hold) slowing pointer by 30–70% (default 40%)

## Phase 3 — Differentiators: Macros & App Wheel 2.0
- [x] `US-6.1` (`Agent-Actions`): `MacroExecutionEngine` (Shortcut, Wait, Open/Focus App, Type Text, Built-in Action, macOS Shortcut, 3+ starter templates)
- [x] `US-6.2` (`Agent-Actions`): Macro safety (`Esc` / Global Pause `≤50ms` abort, Secure Input skip, no recursion, max 50 steps)
- [x] `US-7.1` (`Agent-UI`): App Wheel 2.0 slice types (Built-in Action, Macro, macOS Shortcut, Web URL + Launchy compatibility)
- [x] `US-7.2` (`Agent-UI`): Nested Group sub-wheels (max 2 levels)
- [x] `US-7.3` (`Agent-UI`): Per-app App Wheel palettes via E2 profile engine
- [x] `US-7.4` (`Agent-UI`): Recent Downloads inline "Grant Permission" action

## Phase 4 — Device Profiles, Advanced Scrolling & Horizontal/Tilt Wheel
- [x] `US-8.1` (`Agent-Rules`): `IOHIDDeviceWatcher` (`VID/PID/name`) + per-device profiles (`App > Device > Global` precedence)
- [x] `US-8.2` (`Agent-Rules`): Per-device vertical/horizontal direction toggles (including Trackpad & Magic Mouse rows)
- [x] `US-9.1`–`US-9.8` (`Agent-Core`): Advanced scroll filters (Precision modifier, End bounce, Glide stop, Remote/VM double-reversal guard, Synthetic filter, Sticky modifiers, `⌘+scroll` pinch zoom, Reverse-pulse filter) — all default OFF
- [x] `US-10.1` (`Agent-Actions`): Horizontal / Tilt wheel mapping to virtual button actions
- [x] `US-10.2` (`Agent-Actions`): Screen-edge & menu-bar scroll (brightness / volume + Mini HUD, disabled in fullscreen, default OFF)

## Phase 5 — Optional Hardware, Backup, Security Audit & Final Build
- [ ] `US-11.1`–`US-11.4` (`Agent-Platform`): Isolated optional Logitech HID++ module (default OFF, banner, thumb wheel/gesture, wake restore, BLE M720 compat)
- [ ] `US-12.1` (`Agent-Rules`): Full `.sideclick.json` backup/selective export with dangerous-action confirmation & zero clipboard/downloads export
- [ ] `US-13.1` (`Agent-QA`): Final regression suite, 8/6-language & jargon audit, `security-audit-gate` (`SECURITY_AUDIT.md`), `THREAT-MODEL.md`, `CHANGELOG.md`, and final ad-hoc signed `dist/` test-ready build
