# SideClick release pipeline

Publishing is **not ready**. A run with `publish=true` stops on purpose until the [release gates](#before-the-first-production-release) are done. Staging runs work without any credentials.

How Sparkle is built, staged and signed is defined in [SPARKLE_DEPENDENCY.md](SPARKLE_DEPENDENCY.md).

## Staging

In GitHub Actions, run **Build & Release SideClick DMG** with `publish=false`. Locally:

```bash
export SIDECLICK_SPARKLE=1 VERSION=2.3.1
Scripts/prepare_sparkle.sh
Scripts/build_app.sh
Scripts/test_sparkle_update.sh
DMG_LAYOUT=plain Scripts/create_dmg.sh
Scripts/package_release_archives.sh
```

- Without `SPARKLE_PUBLIC_ED_KEY`, the build passes verification but does not offer in-app updates. Every other setting must still be correct.
- A real update is tested with disposable keys and a separate test app.

### DMG layouts

| `DMG_LAYOUT` | Use |
|---|---|
| `finder` (default) | Styled window for releases. Uses `create-dmg` if installed, otherwise Finder scripting. |
| `plain` | App and Applications shortcut without styling. Needs no Finder; use it for staging on a locked or remote Mac. |

`AppleEvent timed out (-1712)` means Finder did not answer, for example because the screen is locked. Unlock the Mac, or use `plain`.

## Artifacts

- `SideClick-<version>.dmg` and `.dmg.sha256`: first installation
- `SideClick-<version>.zip` and `.zip.sha256`: in-app updates
- `appcast.xml`: signed feed, served from `https://github.com/koraymers/SideClick/releases/latest/download/appcast.xml`

Every published release needs all five. The feed address always points to the latest release, so a release without `appcast.xml` breaks in-app update checks.

## Versioning

- `CFBundleVersion` comes from `Resources/BUILD_NUMBER`, never from `github.run_number`. Increase it for every release; a test keeps `Resources/Info.plist` in step.
- The build stops unless the number is higher than the one in the latest published release. Only the latest release is compared.
- Published `v2.3.0` reports build `4` because an earlier workflow used `github.run_number`. Source builds had already reached 34, so releases continue from 35.
- A publishing run stops if the version's tag already exists.

## Production checks

With `publish=true`, a run stops if any of these is not met:

1. The version is new and the build number is higher than the published one.
2. Sparkle is included, `SPARKLE_PUBLIC_ED_KEY` is valid and `SIGN_IDENTITY` is a stable identity, not ad-hoc.
3. All executables are hardened, without entitlements, and the update settings match exactly.
4. The zip and the appcast verify with the public key **inside the packaged app**, and the appcast describes that exact app. This catches a private key that does not belong to the shipped public key.
5. `ALLOW_PRODUCTION_RELEASE=true`. The result is a draft release that a maintainer publishes.

Only the signing job, in the `sparkle-release` environment, can read `SPARKLE_ED25519_PRIVATE_KEY`.

## Before the first production release

- [ ] Create a stable signing certificate and add a workflow step that imports it and sets `SIGN_IDENTITY`. This step does not exist yet.
- [ ] Name an owner for the certificate and the private update key, with an offline backup of both.
- [ ] Add required reviewers to the `sparkle-release` environment.
- [ ] Complete a staging run in GitHub Actions.
- [ ] Complete items 20–27 in [MANUAL_QA_QUEUE.md](../MANUAL_QA_QUEUE.md) and the gates in [SPARKLE_DEPENDENCY.md](SPARKLE_DEPENDENCY.md#release-gates).
