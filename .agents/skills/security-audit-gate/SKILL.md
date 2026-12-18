---
name: security-audit-gate
description: Automated static security, supply-chain, entitlements, secret-scanning, and macOS sandbox/privacy audit before final release build.
---

Write results to `SECURITY_AUDIT.md`:
1. Continuous Input Tap Audit: Verify `keyDown` / `keyUp` / `NX_KEYDOWN` do NOT exist in continuous `CGEventTap` mask creation.
2. Secret & Credential Scan: Regex scan across tracked files for hardcoded API keys, tokens, private keys, or credentials (0 hits required).
3. Entitlements & `Info.plist` Least-Privilege Audit: Verify absence of Screen Recording, Camera, Microphone, Location, Contacts, Full Disk Access, `allow-jit`, `allow-unsigned-executable-memory`.
4. Command/Script Injection & Safe Process Execution: Audit `Process()`, `NSAppleScript`, `URL(string:)`, `FileManager` paths for untrusted interpolation or path traversal.
5. Import/Macro Deserialization Hardening: Verify `.sideclick.json` import enforces schema validation, size limits, zero auto-execution, explicit dangerous-action confirmation, and `IsSecureEventInputEnabled()` gating.
6. Dependency & Supply-Chain Check: Inspect `Package.swift` / `Package.resolved` for pinned versions, HTTPS-only URLs, zero unexpected deps.
7. Privacy & Clipboard Leak Audit: Verify transient/concealed types skipped and RAM-only wipe observers exist for `screensDidSleepNotification`, screen lock, and quit.
8. Zero-Network-When-Disabled Verification: Verify automatic update checks make zero requests when disabled.
