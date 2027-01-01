# SideClick release pipeline

Production publishing stays disabled until the maintainer approves a staging run.

## Sparkle contract

Release builds use Claude's static Sparkle 2.11.2 dependency.

1. `Scripts/prepare_sparkle.sh`
2. `SIDECLICK_SPARKLE=1` on every `swift build`
3. `Scripts/stage_sparkle.sh` before signing
4. Sign `Contents/MacOS/Autoupdate`, `Contents/MacOS/Updater.app`, then the host
5. `Scripts/verify_sparkle_bundle.sh`

Do not embed `Sparkle.framework`. Do not add an rpath.

## Versioning

- `CFBundleVersion` comes from `Resources/BUILD_NUMBER`.
- Current value is `35`.
- Never use `github.run_number`.
- Release builds require the number to be higher than the latest published `CFBundleVersion`.
- Published `v2.3.0` currently reports build `4` because an earlier workflow stamped `github.run_number`.

## Artifacts

- `SideClick-<version>.dmg`
- `SideClick-<version>.dmg.sha256`
- `SideClick-<version>.zip`
- `SideClick-<version>.zip.sha256`
- `appcast.xml`

Feed URL:

`https://github.com/koraymers/SideClick/releases/latest/download/appcast.xml`

## Staging and production

- Staging (`publish=false`) builds DMG and zip with no production secrets.
- Production signing uses environment `sparkle-release` and `SPARKLE_ED25519_PRIVATE_KEY`.
- Production builds fail if `SPARKLE_PUBLIC_ED_KEY` is missing.
- Publish also requires `ALLOW_PRODUCTION_RELEASE=true`.

## Info.plist

- `SUFeedURL`
- `SUPublicEDKey`
- `SURequireSignedFeed=true`
- `SUVerifyUpdateBeforeExtraction=true`
- `SURequireFeedBundleIdentifier=true`
- `SUEnableAutomaticChecks=false`
- `SUAllowsAutomaticUpdates=false`
