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
