# SideClick Manual Hardware QA Queue

Physical-device, sleep/wake, ProMotion 120 Hz, and multi-monitor verification checklist populated during autonomous execution.

| Story | Verification Steps | Expected Result |
|---|---|---|
| `[Baseline]` | Connect a 5-button external mouse (USB or Bluetooth) and launch SideClick | Mouse name & 5 buttons detected automatically in Visual Mouse Map; M4/M5 glow on physical press |

## Phase 0 — Reliability, Permissions & Onboarding
1. [ ] Fresh launch requests only Accessibility (zero prompts for Downloads/Automation/Screen Recording).
2. [ ] Permissions tab shows live badges for Accessibility, Downloads Folder, and Automation plus Fn (🌐) conflict check with "Open Keyboard Settings".
3. [ ] Put Mac to sleep and wake (or switch external display 60 Hz ↔ 120 Hz): smooth scrolling and side buttons continue working without relaunch; Clipboard History is wiped on screen lock/sleep.
4. [ ] Onboarding displays 3 feel cards ("Like Mac", "Like Windows", "Set up later") and an embedded live Mouse Test area.

## Phase 1 — Per-App Profiles, Templates, Actions & Quick Wins
5. [ ] Shortcuts tab displays App Pills (`[Global] [App] [+ Starter Templates]`), dimmed inherited vs accent overridden buttons, and `↺ Reset to Global`.
6. [ ] Menu bar dropdown shows "Customize for [Frontmost App]…" and switches directly to that app pill.
7. [ ] Scroll Settings wraps advanced physics sliders inside `DisclosureGroup("Advanced")` with live `.monospacedDigit()` readouts and "Reset to Defaults".
8. [ ] Menu Bar Right-Click Action defaults to Off; when set to Pause/Reverse/Mouse Test, right-clicking the menu bar icon performs the action while left-clicking opens the menu.
9. [ ] Media/Audio, Line Start (`⌘←`), Line End (`⌘→`), and Smart Zoom trigger accurately on physical hardware.

## Phase 2 — Gestures, Auto-Scroll, Compass HUD & Pointer Precision
10. [ ] Gestures tab: enable Gestures (OFF by default), apply Spaces/Browser preset, click "Preview Compass" and verify non-activating frosted-glass Compass HUD renders cleanly in Light/Dark/Reduce Motion.
11. [ ] Middle-click Auto-Scroll & Drag-to-Scroll: verify tap vs hold-drag conflict split and smooth 60/120 Hz inertial scrolling.
12. [ ] Pointer tab: test Mac Default / Like Windows / Precision presets and Precision Mode (Hold) 40% slowdown on external mouse; verify Trackpad is untouched and system settings restore on Pause or Quit.

## Phase 3 — Macros & App Wheel 2.0
13. [ ] Macros tab: enable Macros (OFF by default), add a starter template, press `Esc` mid-wait to confirm immediate abort + HUD notice, and test a `Type Text` macro while focused in a password field (Secure Input) to verify automatic skip + HUD warning.
14. [ ] App Wheel 2.0: verify inline "Grant Permission" CTA appears when Downloads access is not active and disappears after granting access; test Web Link, Macro, Apple Shortcut, and 2-level Group sub-wheel slices.

## Phase 4 — Device Profiles, Advanced Scrolling & Tilt / Screen-Edge Scroll
15. [ ] Devices tab: connect 2 external mice + Built-in Trackpad / Magic Mouse rows; verify `App > Device > Global` precedence and independent vertical/horizontal scroll direction toggles.
16. [ ] Scrolling tab: verify all 8 Advanced Scroll Filters (`US-9.1`–`9.8`), Tilt Wheel (`US-10.1`), and Screen-Edge / Menu-Bar Scrolling (`US-10.2`) default OFF and behave cleanly when enabled (with automatic fullscreen suppression).

## Phase 5 — Optional Logitech Module, Secure `.sideclick.json` Backup & Final Verification
17. [ ] Devices tab (with a Logitech mouse connected): confirm non-intrusive opt-in banner appears while module is OFF; test enabling Thumb Wheel, Gesture Button, Restore After Sleep, and Bluetooth Multi-Device Compatibility.
18. [ ] Settings → Backup: test Full Backup and Selective Export (`.sideclick.json`); import a backup containing `Type Text` or `Lock Screen` and verify the warning confirmation dialog lists the sensitive actions before applying, and confirm exported JSON contains zero clipboard/downloads entries.
19. [ ] Launch `open dist/SideClick.app`, verify menu bar icon, Light/Dark/High Contrast/Reduce Motion, and language switching across all 8 languages (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`).

## Release packaging — Sparkle pipeline
20. [ ] On a Mac, install `dist/SideClick.app` from the DMG by dragging to Applications, then confirm Accessibility and Input Monitoring still match the pre-update grants after a later Sparkle update.
21. [ ] Confirm Gatekeeper first-launch behavior for the ad-hoc DMG, then confirm a Sparkle zip update relaunches without a second quarantine prompt.
22. [ ] Confirm the packaged app loads with Hardened Runtime and embedded Sparkle helpers (`Autoupdate`, `Updater.app`) after inside-out signing.
23. [ ] With Settings open and a sheet showing (for example a shortcut editor), choose Quit from the menu bar: the app quits, and a setting changed a moment earlier is still there after reopening.
24. [ ] Accept an in-app update while a sheet is open in Settings: the sheet closes and the new version opens.
25. [ ] Settings → Updates: in-app updates are off on a fresh install and after "Reset to Defaults"; a Homebrew install shows only the Homebrew instructions.
26. [ ] Build the DMG on an unlocked Mac with `DMG_LAYOUT=finder` and check the background, icon positions and Applications shortcut in Light and Dark Mode.
27. [ ] Repeat items 20–24 on macOS 13, with the app in `/Applications` and downloaded through a browser.
28. [ ] Before the first Sparkle release: run the release workflow with only a version on a test fork; the release contains just the DMG and `.sha256`, and the app's Settings → Updates only announces new versions.
29. [ ] On a test fork with a published Sparkle release, publish a DMG release: it contains the same `appcast.xml`, and a check in the older Sparkle app finishes without an error.
