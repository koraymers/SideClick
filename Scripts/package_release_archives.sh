#!/usr/bin/env bash
# Create Sparkle zip + SHA-256 files next to the DMG.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="SideClick"
DIST_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/${APP_NAME}.app"
VERSION="${VERSION:-}"
if [[ -z "${VERSION}" ]]; then
    VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "${APP_BUNDLE}/Contents/Info.plist")"
fi

if [[ ! "${VERSION}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "HATA: Gecersiz VERSION: ${VERSION}" >&2
    exit 1
fi
if [[ ! -d "${APP_BUNDLE}" ]]; then
    echo "HATA: ${APP_BUNDLE} yok." >&2
    exit 1
fi

DMG_PATH="${DIST_DIR}/${APP_NAME}-${VERSION}.dmg"
ZIP_PATH="${DIST_DIR}/${APP_NAME}-${VERSION}.zip"
if [[ ! -f "${DMG_PATH}" ]]; then
    echo "HATA: ${DMG_PATH} yok. Once Scripts/create_dmg.sh calistirin." >&2
    exit 1
fi

rm -f "${ZIP_PATH}" "${ZIP_PATH}.sha256"
ditto -c -k --sequesterRsrc --keepParent "${APP_BUNDLE}" "${ZIP_PATH}"

DMG_SHA="$(shasum -a 256 "${DMG_PATH}" | awk '{print $1}')"
ZIP_SHA="$(shasum -a 256 "${ZIP_PATH}" | awk '{print $1}')"
echo "${DMG_SHA}  ${APP_NAME}-${VERSION}.dmg" > "${DMG_PATH}.sha256"
echo "${ZIP_SHA}  ${APP_NAME}-${VERSION}.zip" > "${ZIP_PATH}.sha256"

echo "==> Zip hazir: ${ZIP_PATH}"
echo "==> DMG SHA-256: ${DMG_SHA}"
echo "==> Zip SHA-256: ${ZIP_SHA}"
