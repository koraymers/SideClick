# SideClick Automation Setup Guide

This repository uses a PR-first pipeline across **GitHub Actions**, **CodeRabbit**, **IronBee AI**, **Auto-Merge**, and **SpacefastHQ**. All workflow files are already committed and SHA-pinned. Complete the 3 external app connections below once to activate every integration.

## 1. CodeRabbit (PR Code Review)
1. Install the **CodeRabbit** GitHub App on `koraymers/SideClick`:
   https://github.com/apps/coderabbitai
2. No repository secrets are required. CodeRabbit reads `.coderabbit.yaml` automatically on every non-draft PR targeting `main`.

## 2. IronBee AI (PR & Scheduled QA / Security)
1. Install the **IronBee** GitHub App on `koraymers/SideClick` (from your IronBee Console).
2. Add the repository secret in **Settings → Secrets and variables → Actions → Secrets**:
   - `IRONBEE_API_KEY` *(required to activate `.github/workflows/ironbee.yml`)*
   - `ANTHROPIC_API_KEY` *(optional — only needed if running IronBee in `local` mode on GitHub runners)*
3. Optional repository **Variables** (**Settings → Secrets and variables → Actions → Variables**):
   - `IRONBEE_VERIFICATION_MODE`: `platform` (default) or `local`
   - `IRONBEE_VERIFICATION_TYPE`: `web` (default), `api`, `ios`, or `android`
   - Note: SideClick is a native macOS app (`arm64`). Until a web preview or macOS-supported IronBee target is linked, `ironbee.yml` safely checks for `IRONBEE_API_KEY` and skips with a notice when unset.

## 3. SpacefastHQ (Post-Merge Deploy)
You can connect Spacefast in either of two ways:
- **Option A — Spacefast GitHub App (simplest):** Connect `koraymers/SideClick` from your Spacefast Dashboard → **Builds → Connect GitHub**.
- **Option B — GitHub Actions Secret (used by `.github/workflows/deploy.yml`):**
  1. Run `sf git origin` locally with the Spacefast CLI to retrieve your signed remote URL (`https://t:sfp_v1...@git.spacefast.com/...`).
  2. Save that URL as the repository secret **`SPACEFAST_GIT_URL`** under **Settings → Secrets and variables → Actions → Secrets**.
  3. Every merge to `main` automatically builds the macOS DMG artifact (`SideClick-<version>.dmg`) and deploys to Spacefast (masked cleanly in logs). While `SPACEFAST_GIT_URL` is unset, the macOS DMG artifact still builds and uploads while the deploy step skips gracefully with a notice.

## Workflow Overview

| Workflow | Trigger | Purpose |
|---|---|---|
| `ci.yml` (`CI Tests`) | PR & push to `main` | Swift 6.2 (`macos-26`) `swift test`, `SideClickVerify`, release build |
| `security-qa.yml` (`Security & QA Audit`) | PR, push, weekly Mon 06:00 UTC | Static event-tap, secrets, `Info.plist`, safe `Process`, privacy & SHA-pin checks |
| `ironbee.yml` (`IronBee QA & Security`) | PR, weekly Mon 07:00 UTC, manual | IronBee AI QA & security verification (active once `IRONBEE_API_KEY` is set) |
| `auto-merge.yml` (`Auto-Merge PR`) | PR events | Enables GitHub native Squash Auto-Merge on same-repo, non-draft PRs (skip via `do-not-merge` label) |
| `deploy.yml` (`Post-Merge Build & Spacefast Deploy`) | Push to `main`, manual | Builds DMG artifact on `macos-26` + deploys to Spacefast (when `SPACEFAST_GIT_URL` is set) |
| `release.yml` (`Build & Release SideClick DMG`) | Manual `workflow_dispatch` | Publishes a DMG & SHA-256 release by default. Signed in-app updates are opt-in (`sparkle`) and need extra setup; see [RELEASE.md](../docs/RELEASE.md) |
| `update-feed-check.yml` (`Update Feed Check`) | Release changes, manual | Fails if the latest release would break in-app updates for existing users |

## Bypassing Auto-Merge on a PR
- Keep the PR as **Draft**, or
- Add the label **`do-not-merge`** to hold it for manual review.
