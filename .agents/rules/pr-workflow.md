# SideClick PR-First Workflow Rule

Every change in this repository MUST go through a Pull Request targeting `main`:

1. Branch from `main` using `feat/<slug>`, `fix/<slug>`, `chore/<slug>`, or `docs/<slug>`.
2. Run `swift run --disable-sandbox SideClickVerify` (and local static checks) before pushing.
3. Open a PR with `gh pr create` filling out `.github/pull_request_template.md`.
4. Never disable or bypass GitHub Actions:
   - **CI Tests** (`ci.yml`) — Swift 6.2 (`macos-26`) unit tests, `SideClickVerify`, release build.
   - **Security & QA Audit** (`security-qa.yml`) — event-tap safety, secrets, least-privilege `Info.plist`, SHA pinning, privacy hygiene.
   - **CodeRabbit** (`.coderabbit.yaml`) — automated PR code review.
   - **IronBee QA & Security** (`ironbee.yml`) — automated QA/security check once `IRONBEE_API_KEY` is configured.
5. **Auto-Merge PR** (`auto-merge.yml`) enables GitHub Squash Auto-Merge automatically on non-draft, same-repo PRs (unless labeled `do-not-merge`), merging and deleting the branch once required checks pass.
6. **Post-Merge Build & Spacefast Deploy** (`deploy.yml`) builds the macOS DMG artifact and deploys to Spacefast once `SPACEFAST_GIT_URL` is configured.
