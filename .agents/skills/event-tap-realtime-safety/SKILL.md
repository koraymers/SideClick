---
name: event-tap-realtime-safety
description: Real-time safety rules for macOS CGEventTap, 120 Hz scroll physics, sleep/wake recovery, gesture recognition, and sniper pointer precision.
---

1. Single input layer: native `CGEvent` and optional vendor HID++ events route through one session manager; never create a second continuous tap.
2. Never add `keyDown` / `keyUp` to the continuous tap mask. Use `flagsChanged` for `Fn` detection, temporary monitor only while a macro runs (`Esc`), and `NSEvent.addLocalMonitorForEvents` only while a shortcut recorder has focus.
3. Zero disk I/O, `UserDefaults`, JSON decoding, networking, or lock contention inside the tap callback. Read compiled immutable snapshots only.
4. Handle `tapDisabledByTimeout` and `tapDisabledByUserInput` by re-enabling and logging. If `tapCreate` returns `nil`, surface a menu bar warning instead of crash-looping.
5. Reinitialize tap, scroll engine, and display link on `NSWorkspace.didWakeNotification` and `didChangeScreenParametersNotification` (ProMotion 120 Hz aware).
6. Verify macOS Y-axis polarity (`dy < 0` up, `dy > 0` down) with unit tests. For Sniper mode, scale `kCGMouseEventDeltaX/Y` and prevent cursor jitter.
7. Always check `IsSecureEventInputEnabled()` before text typing or paste actions.
