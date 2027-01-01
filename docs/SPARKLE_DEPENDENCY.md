# Sparkle Dependency

SideClick links [Sparkle](https://sparkle-project.org) 2.11.2 **statically**. Status: approved for implementation and staging validation, not yet for release (see [Release gates](#release-gates)).

## Why static

SideClick has no paid Apple Developer membership, so its signature carries no Team ID. Under Hardened Runtime, macOS then refuses to load the normal `Sparkle.framework` and the app crashes at launch. The other ways around this weaken security: an entitlement that disables library validation, or an unhardened executable (THREAT-MODEL I10).

Code linked into the app needs no library loading, so every executable stays hardened with no entitlements. The source is unmodified; only build settings differ. Sparkle does not document static linking, so each upgrade must be re-tested. With a Developer ID, the standard dynamic framework becomes possible and should be reconsidered.

## Commands

| Command | Purpose |
|---|---|
| `swift build`, `swift test`, `swift run SideClickVerify` | Work on a fresh checkout. No Sparkle, no preparation. |
| `Scripts/prepare_sparkle.sh` | Build the dependency (about 35 s, once). Needs full Xcode and network access to GitHub. |
| `Scripts/prepare_sparkle.sh --check` | Verify prepared output without building or downloading. |
| `SIDECLICK_SPARKLE=1 swift build` | Build with in-app updates. Fails if Sparkle is not prepared. |
| `Scripts/stage_sparkle.sh <App.app>` | Copy tools, resources and license into an unsigned bundle. |
| `Scripts/verify_sparkle_bundle.sh <App.app>` | Check a signed bundle. |
| `Scripts/test_sparkle_update.sh` | Real update, tampering and injection tests with throwaway keys. Needs a graphical session. |

None of these need production credentials. Output goes to `Dependencies/Sparkle/artifacts/`, which git ignores:

```
SparkleStatic.xcframework   static library and headers (arm64)
Tools/                      Autoupdate, Updater.app
Resources/                  interface files and 8 languages
bin/                        sign_update, generate_appcast, generate_keys (release use only, never shipped)
LICENSE  BUILD-INFO  LAYOUT  MANIFEST.sha256
```

## Integrity

- `Dependencies/Sparkle/sparkle.lock` pins the commit and a SHA-256 over every source file. Both are checked before and after the build; a mismatch stops it.
- Sparkle's own lock file pins its one dependency, `swift-argument-parser`. Only the tools in `bin/` use it.
- `MANIFEST.sha256` detects output that changed after the build, and `LAYOUT` detects lost executable permissions and changed links. Both are created locally, so they show accidental changes or a damaged cache. They are **not** proof of origin.
- `BUILD-INFO` records the commit, recipe and Xcode version. Changing the lock file or the script triggers a rebuild.
- Repeated builds on one machine with Xcode 27.3 produced bit-identical executables and library. A compiled interface file (`.nib`) can differ between builds, and other Xcode versions may change any file, so do not compare `MANIFEST.sha256` between machines.

## Import contract (app code)

1. Put coordinator, modes and the `UpdateBackend` protocol in `SideClickCore`, without Sparkle, so tests run on a fresh checkout.
2. Put Sparkle code in one `SideClickApp` file, wrapped in `#if SIDECLICK_SPARKLE`. Do not use `canImport(Sparkle)`; stale build output can make it true.
3. Without the flag, or if any `Info.plist` value differs from the table below, in-app updates are unavailable: fall back to `notifyOnly`.
4. Create `SPUUpdater` only in `inApp` mode and after consent, then call `start()`. Never create it in `homebrew` or `notifyOnly`.
5. Keep `automaticallyChecksForUpdates`, automatic downloads and system profiling off. SideClick runs the check after launch itself, so Sparkle needs no timer.
6. Sparkle quits through `applicationWillTerminate`, not `AppState.shutdownAndQuit()`, so cleanup (pending settings, pointer, event tap) belongs there. Close open sheets before an installation; an attached sheet blocks the quit.
7. Sparkle's window follows the macOS language order, not SideClick's own language setting.

## Packaging contract (build and release)

1. Select Xcode, then run `Scripts/prepare_sparkle.sh`. A CI cache key must include the lock file, the script and the Xcode version.
2. Set `SIDECLICK_SPARKLE=1` for **every** `swift build` call, including `--show-bin-path`.
3. Once the bundle and its `Info.plist` are complete, and before signing, run `Scripts/stage_sparkle.sh`.
4. Sign inside-out, without `--deep` and without entitlements. Change nothing in the bundle afterwards:

   ```bash
   codesign --force --options runtime --identifier com.sideclick.app.Autoupdate --sign "$ID" "$APP/Contents/MacOS/Autoupdate"
   codesign --force --options runtime --sign "$ID" "$APP/Contents/MacOS/Updater.app"
   codesign --force --options runtime --sign "$ID" "$APP"
   ```

5. Run `Scripts/verify_sparkle_bundle.sh`, adding `--allow-unconfigured` only for staging builds without a key. It excuses a missing or empty `SUPublicEDKey` and nothing else. Also run `Scripts/test_sparkle_update.sh` in CI: signature checks pass even on apps that crash at launch.
6. `Info.plist` needs these keys:

   | Key | Value |
   |---|---|
   | `SUFeedURL` | exactly `https://github.com/koraymers/SideClick/releases/latest/download/appcast.xml` |
   | `SUPublicEDKey` | public key from the release owner (32 bytes, standard Base64) |
   | `SURequireSignedFeed`, `SUVerifyUpdateBeforeExtraction`, `SURequireFeedBundleIdentifier` | `true` |
   | `SUEnableAutomaticChecks`, `SUAllowsAutomaticUpdates`, `SUAllowsPackageUpdates` | `false` |

   Flags must be real booleans; `1`, `0` and text are rejected. `Scripts/check_update_config.py` holds these rules for packaging and `UpdateChecker.supportsInAppUpdates` for the app. Change both together; a test compares them.

7. The feed needs `<sparkle:bundleIdentifier>com.sideclick.app</sparkle:bundleIdentifier>` and must be signed after its last edit. Pass the private key to `sign_update` with `--ed-key-file -`, never as an argument. Then run `Scripts/verify_release_update.sh <zip> <appcast> <version>`, which checks both with the public key inside the packaged app.
8. `CFBundleVersion` must increase with every release (see [RELEASE.md](RELEASE.md#versioning)).

The bundle identifier is compiled into Sparkle. It must equal `CFBundleIdentifier`, or installation fails; `stage_sparkle.sh` checks this.

## Licensing

Sparkle is MIT-licensed and includes components under BSD-style and zlib-style licenses. `Dependencies/Sparkle/LICENSE` is the complete upstream text. Staging places it in the app at `Contents/Resources/Licenses/Sparkle.txt`, which satisfies the notice requirement for binary distribution. Do not remove it.

## Upgrading Sparkle

1. Read Sparkle's release notes and security advisories, and review the source changes between the two tags.
2. Update version and commit in `sparkle.lock`. Get the commit from the release tag and compare it with the GitHub release page.
3. Recalculate the source hash in a clean checkout of that commit:

   ```bash
   git -c core.quotePath=false ls-files -z | xargs -0 shasum -a 256 | shasum -a 256
   ```

4. Copy the new `LICENSE` to `Dependencies/Sparkle/LICENSE` and review any change.
5. Run `prepare_sparkle.sh`, `test_sparkle_update.sh`, the normal test suites and a `SIDECLICK_SPARKLE=1` release build.
6. Update the version in this document and repeat the release gates that the change affects.

## Release gates

Not yet tested, and required before in-app updates are enabled for users:

- Accessibility and Input Monitoring survive an update signed with the stable self-signed certificate. Ad-hoc signatures change with every build and are expected to lose both.
- Updating inside `/Applications`, and from a downloaded (quarantined) copy.
- macOS 13.
- A release pipeline run that succeeds from start to finish.
- A named owner and offline backup for the certificate and the private update key. Without a Developer ID, Sparkle documents no way to replace a lost update key.
