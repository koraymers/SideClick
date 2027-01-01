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

1. copies the `appcast.xml` of the newest published Sparkle release unchanged, after checking its signatures with the key in the app it offers;
2. stops before publishing if that file is missing, outdated or altered, or if the version is already a Sparkle release;
3. checks the published result again, in case a Sparkle draft was published at the same moment.

Before the first Sparkle release there is no feed, and nothing is added.

**Limit:** the kept feed still offers the last Sparkle version, so these users are told they are up to date and do **not** receive the DMG release. After the first Sparkle release, ship important fixes as Sparkle releases too. The workflow shows a warning as a reminder.

**Releases made by hand** skip the workflow. Mark them as a pre-release, or add the feed yourself:

```bash
Scripts/update_feed.sh keep /tmp/feed
gh release upload v2.5.0 /tmp/feed/appcast.xml --clobber --repo koraymers/SideClick
```

The same commands repair a latest release whose feed is missing or outdated. The **Update Feed Check** workflow fails in both cases. It reports the problem after publication; it cannot prevent it.

Do not delete a Sparkle release that the current feed points to, or its zip: the update would no longer download.

### Restoring a lost feed

If the newest Sparkle release itself has lost its `appcast.xml`, `keep` has nothing to copy, and DMG releases stop until the feed is back. The examples use `v2.4.0` as that release. Start with its original zip:

```bash
mkdir -p /tmp/restore
gh release download v2.4.0 --pattern SideClick-2.4.0.zip --dir /tmp/restore --repo koraymers/SideClick
```

1. **From a copy.** Look in the `sideclick-release-signed` artifact of the original workflow run (GitHub deletes artifacts after a while, 90 days by default), in a later DMG release, or in your own backup. Save it as `/tmp/restore/appcast.xml` and check it against the zip:

   ```bash
   Scripts/verify_release_update.sh /tmp/restore/SideClick-2.4.0.zip /tmp/restore/appcast.xml 2.4.0
   ```

2. **Without a copy,** the key owner creates a new feed for the same zip. Use the original private key; the script checks the result against the key in the app and deletes a feed that does not match:

   ```bash
   Scripts/prepare_sparkle.sh
   SPARKLE_ED_KEY_FILE=/path/to/private-key Scripts/generate_signed_appcast.sh /tmp/restore 2.4.0
   ```

Only after the check passes, upload the feed to the Sparkle release. If a newer DMG release is the latest one, upload the same file there too:

```bash
gh release upload v2.4.0 /tmp/restore/appcast.xml --clobber --repo koraymers/SideClick
gh release upload v2.5.0 /tmp/restore/appcast.xml --clobber --repo koraymers/SideClick
Scripts/update_feed.sh check
```

If the zip is lost too, restore the original file from the same artifact or backup. A rebuilt zip does not match the signed feed.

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
- DMG releases run one after another, so that two cannot take the same number. Further ones wait in a queue. If publishing fails, start a new run instead of re-running only the failed job, which would reuse the old number.
- A Sparkle draft does not count as published. If a DMG release comes out while a draft is waiting, its number can equal or exceed the draft's. Then delete the draft, raise `Resources/BUILD_NUMBER` and build it again.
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

Required once, before the first Sparkle release. Work from top to bottom, and leave `ALLOW_PRODUCTION_RELEASE` unset until the last step:

- [ ] Create a stable signing certificate and add a workflow step that imports it and sets `SIGN_IDENTITY`. This step does not exist yet.
- [ ] Name an owner for the certificate and the private update key, with an offline backup of both.
- [ ] Create the `sparkle-release` environment under **Settings → Environments** and add required reviewers.
- [ ] The key owner creates the update key on their own Mac. This stores the private key in the login keychain and prints the public key:

  ```bash
  Scripts/prepare_sparkle.sh
  Dependencies/Sparkle/artifacts/bin/generate_keys --account SideClick
  ```

- [ ] Set the public key as a repository **variable**, and the private key as a **secret of the `sparkle-release` environment**, not of the repository:

  ```bash
  Dependencies/Sparkle/artifacts/bin/generate_keys --account SideClick -x /path/to/private-key
  gh variable set SPARKLE_PUBLIC_ED_KEY --repo koraymers/SideClick --body "<public key>"
  gh secret set SPARKLE_ED25519_PRIVATE_KEY --env sparkle-release --repo koraymers/SideClick < /path/to/private-key
  ```

  Move the exported file to the offline backup and leave no other copy. Never commit it or paste it into a chat or issue.
- [ ] Complete a staging run in GitHub Actions.
- [ ] Complete items 20–27 in [MANUAL_QA_QUEUE.md](../MANUAL_QA_QUEUE.md) and the gates in [SPARKLE_DEPENDENCY.md](SPARKLE_DEPENDENCY.md#release-gates).
- [ ] Only when everything above is done, allow Sparkle releases with a repository **variable**:

  ```bash
  gh variable set ALLOW_PRODUCTION_RELEASE --repo koraymers/SideClick --body true
  ```
