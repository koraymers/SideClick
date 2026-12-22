## Summary
- What changed and why?

## Test Plan
- [ ] `swift run --disable-sandbox SideClickVerify` passes locally
- [ ] `CI Tests` (`macos-26`) passes
- [ ] `Security & QA Audit` passes

## SideClick Safety & Quality Checklist
- [ ] No `keyDown` / `keyUp` added to continuous `CGEventTap` mask
- [ ] No new unnecessary macOS permissions / entitlements (least-privilege preserved)
- [ ] New user-facing strings added in all 8 languages (`en`, `tr`, `es`, `zh-Hans`, `de`, `fr`, `it`, `ru`)
- [ ] UI verified in Light & Dark Mode (WCAG 2.1 AA contrast, Reduce Motion honored)
- [ ] No hardcoded secrets, unsafe shell execution, or unpinned third-party GitHub Actions
- [ ] New features default OFF behind an explicit user toggle (when applicable)
- [ ] Docs/changelog updated without internal/restricted project names
