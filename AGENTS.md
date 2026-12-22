# AGENTS.md — SideClick Agentic Coding Rules

Project: SideClick — macOS (13+, Apple Silicon, Swift 6) menu bar mouse productivity app.
Build:   swift build --disable-sandbox
Test:    swift run --disable-sandbox SideClickVerify

Mandatory Rules:
1. Read the relevant Sources/ files and ARCHITECTURE.md before editing.
2. Only edit files inside your assigned Agent Lane ownership; no unrelated refactors.
3. Never edit shared files (ButtonMapping.swift / AppConfig, SystemAction.swift, L10n.swift, L10n+*.swift) in parallel.
   Write extensions instead: Config+<Feature>.swift, Strings+<Feature>.swift.
   Root Agent consolidates them at each Merge Barrier.
4. Any event tap / scroll pipeline change requires unit tests + a MANUAL_QA_QUEUE.md entry.
5. NEVER add keyDown/keyUp to the continuous event tap mask. Use flagsChanged only for Fn.
   Maintain a single input layer; never spawn a second continuous CGEventTap.
6. ZERO I/O, disk reads, network calls, or blocking locks inside the event tap callback.
7. Every new feature is OFF by default behind a setting; preserve existing behavior.
8. Config changes MUST increment schemaVersion, add deterministic migration, and never delete
   unreadable user configs (always back up as config.corrupt.<timestamp>.json).
9. Every new user-facing string MUST exist in all supported languages (en, tr, es, zh-Hans, de, fr, it, ru — covering all 6 required locales plus Italian and Russian).
   Missing or empty keys must fail SideClickVerify.
10. Zero technical jargon in UI ("HID++", "delta", "event tap", "bundle ID", "PID", "CGEvent").
11. Every new settings screen includes a "Reset to Defaults" control and supports Light/Dark Mode,
    High Contrast, VoiceOver, and Reduce Motion.
12. Security first: pass static security checks (no secrets, no unsafe shell/exec, no extra
    entitlements, Secure Input honored, transient clipboard types ignored).
13. Clean-room: never read or copy code from competitor repositories; rely strictly on this spec.
14. PR-first workflow (always enforced): NEVER push directly to `main`. Create a feature/fix/chore/docs branch, run `swift run --disable-sandbox SideClickVerify` and local checks, push the branch, and open a Pull Request (`gh pr create`). Keep GitHub Actions enabled and let `CI Tests`, `Security & QA Audit`, CodeRabbit, and IronBee checks pass before Auto-Merge (Squash) merges the PR and triggers post-merge build & Spacefast deploy.
