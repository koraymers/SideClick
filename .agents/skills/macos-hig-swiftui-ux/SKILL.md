---
name: macos-hig-swiftui-ux
description: Build calm, accessible, Apple HIG-compliant macOS 13+ SwiftUI/AppKit settings views, progressive disclosure controls, and non-activating HUD overlays for SideClick.
---

1. Put all numeric tuning inside `DisclosureGroup("Advanced")` with live `.monospacedDigit()` labels next to every `Slider`.
2. Use semantic macOS colors and materials only; zero hardcoded hex colors; preserve WCAG >= 4.5:1 contrast.
3. Build floating HUDs, Compass, Trail, and Auto-Scroll indicators as non-activating `NSPanel` overlays that never steal focus.
4. Respect `@Environment(\.accessibilityReduceMotion)`, provide VoiceOver labels, and pair state colors with icons/text.
5. Ban technical jargon (`HID++`, `CGEvent`, `event tap`, `delta`, `bundleID`, `PID`, `IOHIDManager`) in UI copy.
6. Provide a "Reset to Defaults" action on every new settings screen.
