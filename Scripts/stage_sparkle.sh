#!/usr/bin/env bash
# Copies Sparkle's installer tools, resources and license into an app bundle. Run BEFORE code signing.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
die() { echo "ERROR: $*" >&2; exit 1; }
[[ $# -ge 1 && -d "$1/Contents/MacOS" ]] || { echo "Usage: Scripts/stage_sparkle.sh <App.app> [artifacts-dir]" >&2; exit 2; }
CONTENTS="$1/Contents"
ARTIFACTS="${2:-${ROOT_DIR}/Dependencies/Sparkle/artifacts}"

# A custom directory holds a test build and is checked by its own manifest instead of the production recipe.
if [[ $# -ge 2 ]]; then
    (cd "${ARTIFACTS}" && shasum -a 256 -c MANIFEST.sha256 >/dev/null) || die "Sparkle output is missing or modified: ${ARTIFACTS}"
else
    "${ROOT_DIR}/Scripts/prepare_sparkle.sh" --check >/dev/null
fi

APP_ID="$(plutil -extract CFBundleIdentifier raw "${CONTENTS}/Info.plist")"
grep -Fqx -- "HOST_BUNDLE_ID=${APP_ID}" "${ARTIFACTS}/BUILD-INFO" || die "Sparkle was built for another bundle identifier than ${APP_ID}"

mkdir -p "${CONTENTS}/Resources/Licenses"
rm -rf "${CONTENTS}/MacOS/Autoupdate" "${CONTENTS}/MacOS/Updater.app"
cp "${ARTIFACTS}/Tools/Autoupdate" "${CONTENTS}/MacOS/"
cp -R "${ARTIFACTS}/Tools/Updater.app" "${CONTENTS}/MacOS/"
cp -R "${ARTIFACTS}/Resources/." "${CONTENTS}/Resources/"
cp "${ARTIFACTS}/LICENSE" "${CONTENTS}/Resources/Licenses/Sparkle.txt"
echo "==> Sparkle staged in $1; sign Autoupdate, Updater.app, then the app"
