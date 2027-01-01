# SideClick release pipeline

Production publishing stays disabled until the maintainer approves a staging run.

## Versioning

- `CFBundleShortVersionString` is the marketing version `X.Y.Z`.
- `CFBundleVersion` comes from `Resources/BUILD_NUMBER`.
- Current value is `35`. That is above source build `34` and published build `29`.
- Never use `github.run_number` as `CFBundleVersion`.
- Bump `Resources/BUILD_NUMBER` by at least 1 before every public release.

## Artifacts

Each GitHub Release must attach:

- `SideClick-<version>.dmg`
- `SideClick-<version>.dmg.sha256`
- `SideClick-<version>.zip`
- `SideClick-<version>.zip.sha256`
- `appcast.xml`

Sparkle reads:

`https://github.com/koraymers/SideClick/releases/latest/download/appcast.xml`

Enclosure URLs stay versioned:

`https://github.com/koraymers/SideClick/releases/download/v<version>/SideClick-<version>.zip`

`generate_appcast` accepts only one archive type per build. The Sparkle enclosure is the zip. The DMG stays the human and Homebrew installer.

## Signing

- App and nested Sparkle helpers are signed inside-out with Hardened Runtime.
- Do not pass `--deep` to `codesign` when signing.
- Sparkle EdDSA signing uses the maintainer private key.
- The private key is an environment secret: `SPARKLE_ED25519_PRIVATE_KEY`.
- The public key is not a secret: `SPARKLE_PUBLIC_ED_KEY`.
- Pull request workflows never receive these values.

## GitHub setup still required

These steps change GitHub settings. Do not do them from this implementation pass.

1. Create environment `sparkle-release` with required reviewers.
2. Store `SPARKLE_ED25519_PRIVATE_KEY` only on that environment.
3. Store `SPARKLE_PUBLIC_ED_KEY` as an environment or repository variable.
4. Leave `ALLOW_PRODUCTION_RELEASE` unset until staging succeeds.

## Staging

1. Run **Build & Release SideClick DMG** with `publish=false`.
2. Confirm DMG, zip, checksums, signatures, and signed appcast.
3. Install the zip on a Mac and test Sparkle only after the app integration lands.
4. Set `ALLOW_PRODUCTION_RELEASE=true` only after that staging run succeeds.
