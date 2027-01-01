# SideClick release pipeline

There are two kinds of release. Choose when you run **Build & Release SideClick DMG** in GitHub Actions:

| | DMG release (default) | Sparkle release |
|---|---|---|
| Option | `sparkle` off | `sparkle` on |
| Needs | nothing: no certificate, key or variable | everything in [Sparkle setup](#sparkle-setup), **not complete yet** |
| Files | DMG, `.sha256` and, if one exists, the [kept feed](#keeping-the-update-feed) | DMG, zip, both `.sha256`, new `appcast.xml` |
| Signature | ad-hoc, hardened | stable identity, hardened |
| Updates in the app | announces new versions and links to them | installs them after the user agrees |
| Result | published at once | draft, which a maintainer publishes |

Entering only a version publishes a DMG release, as before Sparkle was added. Turn `publish` off for a test build of either kind.

A Sparkle release that lacks anything fails. It never turns into a DMG release; to make one, run the workflow again with `sparkle` off.

How Sparkle is built, staged and signed is defined in [SPARKLE_DEPENDENCY.md](SPARKLE_DEPENDENCY.md).

## Keeping the update feed

Installed copies with in-app updates read `https://github.com/koraymers/SideClick/releases/latest/download/appcast.xml`. GitHub resolves this to the **latest** release. If that release has no `appcast.xml`, update checks fail for these users.

The workflow prevents this. A DMG release:

1. copies the newest published `appcast.xml` unchanged, after checking its signatures with the key in the app it offers;
2. stops before publishing if that file is missing, outdated or altered, or if the version is already a Sparkle release.

Before the first Sparkle release there is no feed, and nothing is added.

**Limit:** the kept feed still offers the last Sparkle version, so these users are told they are up to date and do **not** receive the DMG release. After the first Sparkle release, ship important fixes as Sparkle releases too. The workflow shows a warning as a reminder.

**Releases made by hand** skip the workflow. Mark them as a pre-release, or add the feed yourself:

```bash
Scripts/update_feed.sh keep /tmp/feed
gh release upload v2.5.0 /tmp/feed/appcast.xml --repo koraymers/SideClick
```

The same commands repair a release that is already out. The **Update Feed Check** workflow fails when the latest release has lost the feed. It reports the problem after publication; it cannot prevent it.

Do not delete a Sparkle release that the current feed points to: its zip would no longer download.

## Local builds

DMG only:

```bash
VERSION=2.3.1 Scripts/build_app.sh
DMG_LAYOUT=plain Scripts/create_dmg.sh
```

With Sparkle:

```bash
export SIDECLICK_SPARKLE=1 VERSION=2.3.1
Scripts/build_app.sh
Scripts/test_sparkle_update.sh
DMG_LAYOUT=plain Scripts/create_dmg.sh
Scripts/package_release_archives.sh
```

- Without `SPARKLE_PUBLIC_ED_KEY`, a Sparkle build passes verification but only announces new versions. Every other setting must still be correct.
- `SIDECLICK_SPARKLE` accepts only `0` or `1`. A key without `SIDECLICK_SPARKLE=1` is an error.
- `test_sparkle_update.sh` runs a real update with disposable keys and a separate test app.

### DMG layouts

| `DMG_LAYOUT` | Use |
|---|---|
| `finder` (default) | Styled window for releases. Uses `create-dmg` if installed, otherwise Finder scripting. |
| `plain` | App and Applications shortcut without styling. Needs no Finder; use it for staging on a locked or remote Mac. |

`AppleEvent timed out (-1712)` means Finder did not answer, for example because the screen is locked. Unlock the Mac, or use `plain`.

## Versioning

- `CFBundleVersion` comes from `Resources/BUILD_NUMBER`, never from `github.run_number`. Raise it for every release; a test keeps `Resources/Info.plist` in step.
- The number must be higher than the one in the latest published release. A DMG release uses the published number + 1 if the file was not raised. A Sparkle release stops instead.
- Only the latest release is compared, and it must contain its DMG.
- Published `v2.3.0` reports build `4` because an earlier workflow used `github.run_number`. Source builds had already reached 34, so releases continue from 35.
- A DMG release can be repeated for the same version, which replaces its DMG. A Sparkle release needs a version whose tag does not exist.

## Sparkle release checks

With `sparkle` and `publish` on, a run stops if any of these is not met:

1. `ALLOW_PRODUCTION_RELEASE=true`, the version is new and the build number is higher than the published one.
2. Sparkle is included, `SPARKLE_PUBLIC_ED_KEY` is valid and `SIGN_IDENTITY` is a stable identity, not ad-hoc.
3. All executables are hardened, without entitlements, and the update settings match exactly.
4. The zip and the appcast verify with the public key **inside the packaged app**, and the appcast describes that exact app. This catches a private key that does not belong to the shipped public key.

Only the signing job, in the `sparkle-release` environment, can read `SPARKLE_ED25519_PRIVATE_KEY`.

## Sparkle setup

Required once, before the first Sparkle release:

- [ ] Create a stable signing certificate and add a workflow step that imports it and sets `SIGN_IDENTITY`. This step does not exist yet.
- [ ] Name an owner for the certificate and the private update key, with an offline backup of both.
- [ ] Add required reviewers to the `sparkle-release` environment.
- [ ] Complete a staging run in GitHub Actions.
- [ ] Complete items 20–27 in [MANUAL_QA_QUEUE.md](../MANUAL_QA_QUEUE.md) and the gates in [SPARKLE_DEPENDENCY.md](SPARKLE_DEPENDENCY.md#release-gates).
