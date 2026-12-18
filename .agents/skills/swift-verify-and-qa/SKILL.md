---
name: swift-verify-and-qa
description: Autonomous build, unit/regression testing, performance profiling, and MANUAL_QA_QUEUE maintenance for SideClick.
---

1. Every commit must pass `swift build --disable-sandbox && swift run --disable-sandbox SideClickVerify` (max 3 autonomous fix attempts, else log to `BLOCKERS.md`).
2. Add deterministic unit tests for Gesture Engine, Rule Engine (`App > Device > Global`), Tap Resilience, Config Migration (including corrupt JSON backup & dangerous import detection), and Macro Engine (`Esc`/Global Pause cancel, recursion guard, 50-step cap, Secure Input skip).
3. Append physical-hardware verification steps to `MANUAL_QA_QUEUE.md`.
