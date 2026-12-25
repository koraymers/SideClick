#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="SideClick"
DIST_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/${APP_NAME}.app"
PLIST_PATH="${APP_BUNDLE}/Contents/Info.plist"
PLIST_VERSION=""
PLIST_BUILD=""
if [[ -f "${PLIST_PATH}" ]]; then
    PLIST_VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "${PLIST_PATH}" 2>/dev/null || true)"
    PLIST_BUILD="$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "${PLIST_PATH}" 2>/dev/null || true)"
fi
VERSION="${VERSION:-${PLIST_VERSION:-2.1.1}}"
BUILD_NUMBER="${BUILD_NUMBER:-${PLIST_BUILD:-28}}"
DMG_NAME="${APP_NAME}-${VERSION}.dmg"
DMG_PATH="${DIST_DIR}/${DMG_NAME}"
SHA_PATH="${DMG_PATH}.sha256"
BG_IMAGE="${ROOT_DIR}/Resources/dmg-background.png"
VOL_NAME="${APP_NAME} ${VERSION} (${BUILD_NUMBER})"

if [[ ! -d "${APP_BUNDLE}" ]]; then
    echo "HATA: ${APP_BUNDLE} bulunamadi. Once Scripts/build_app.sh calistirin." >&2
    exit 1
fi

if [[ ! -f "${BG_IMAGE}" ]]; then
    echo "HATA: DMG arka plan gorseli bulunamadi: ${BG_IMAGE}" >&2
    exit 1
fi

rm -f "${DMG_PATH}" "${SHA_PATH}"

if command -v create-dmg >/dev/null 2>&1; then
    echo "==> create-dmg ile surukle-birak DMG kurulum paketi olusturuluyor..."
    create-dmg \
        --volname "${VOL_NAME}" \
        --volicon "${APP_BUNDLE}/Contents/Resources/AppIcon.icns" \
        --background "${BG_IMAGE}" \
        --window-pos 220 140 \
        --window-size 660 440 \
        --icon-size 112 \
        --text-size 13 \
        --icon "${APP_NAME}.app" 155 196 \
        --hide-extension "${APP_NAME}.app" \
        --app-drop-link 485 196 \
        --no-internet-enable \
        "${DMG_PATH}" \
        "${APP_BUNDLE}"
else
    echo "==> Yerel macOS Finder duzenli (surukle-birak) DMG kurulum paketi olusturuluyor..."
    STAGING_DIR="${DIST_DIR}/dmg-staging"
    RW_DMG="${DIST_DIR}/${APP_NAME}-temp-rw.dmg"
    rm -rf "${STAGING_DIR}" "${RW_DMG}"
    mkdir -p "${STAGING_DIR}/.background"

    cp -R "${APP_BUNDLE}" "${STAGING_DIR}/${APP_NAME}.app"
    ln -s /Applications "${STAGING_DIR}/Applications"
    cp "${BG_IMAGE}" "${STAGING_DIR}/.background/background.png"
    chflags hidden "${STAGING_DIR}/.background" "${STAGING_DIR}/.background/background.png"

    # Disk hacim ikonu (.VolumeIcon.icns)
    if [[ -f "${APP_BUNDLE}/Contents/Resources/AppIcon.icns" ]]; then
        cp "${APP_BUNDLE}/Contents/Resources/AppIcon.icns" "${STAGING_DIR}/.VolumeIcon.icns"
        chflags hidden "${STAGING_DIR}/.VolumeIcon.icns"
    fi

    # 1) Okunabilir/yazilabilir gecici DMG olustur
    hdiutil create \
        -volname "${VOL_NAME}" \
        -srcfolder "${STAGING_DIR}" \
        -ov \
        -format UDRW \
        -fs HFS+ \
        "${RW_DMG}"

    # 2) Gecici DMG'yi bagla ve Finder gorunum duzenini (.DS_Store) isle
    ATTACH_OUTPUT="$(hdiutil attach -readwrite -noverify -noautoopen "${RW_DMG}")"
    MOUNT_DIR="$(echo "${ATTACH_OUTPUT}" | awk -F'\t' '/\/Volumes\// {print $NF; exit}')"
    DEVICE="$(echo "${ATTACH_OUTPUT}" | awk '/^\/dev\// {print $1; exit}')"

    if [[ -n "${MOUNT_DIR}" ]]; then
        # Arka plan klasoru ve disk ikonu dosyasini hem BSD hidden hem Finder invisible bayragiyla gizle
        chflags hidden "${MOUNT_DIR}/.background" "${MOUNT_DIR}/.background/background.png" || true
        if [[ -f "${MOUNT_DIR}/.VolumeIcon.icns" ]]; then
            chflags hidden "${MOUNT_DIR}/.VolumeIcon.icns" || true
        fi
        if command -v SetFile >/dev/null 2>&1; then
            SetFile -a C "${MOUNT_DIR}" || true
            SetFile -a V "${MOUNT_DIR}/.background" "${MOUNT_DIR}/.background/background.png" || true
            if [[ -f "${MOUNT_DIR}/.VolumeIcon.icns" ]]; then
                SetFile -a V "${MOUNT_DIR}/.VolumeIcon.icns" || true
            fi
        fi

        # Finder pencere boyutunu, arka plani ve SideClick.app -> Applications konumlarini yaz
        osascript <<EOF || true
tell application "Finder"
    tell disk "${VOL_NAME}"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        try
            set pathbar visible of container window to false
        end try
        set the bounds of container window to {220, 140, 880, 580}
        set viewOptions to the icon view options of container window
        set arrangement of viewOptions to not arranged
        set icon size of viewOptions to 112
        set text size of viewOptions to 13
        set background picture of viewOptions to file ".background:background.png"
        set position of item "${APP_NAME}.app" of container window to {155, 196}
        set position of item "Applications" of container window to {485, 196}
        update without registering applications
        delay 2
        close
    end tell
end tell
EOF
        sync
        hdiutil detach "${DEVICE}" -quiet || hdiutil detach "${MOUNT_DIR}" -force || true
    fi

    # 3) Sikistirilmis nihai UDZO DMG'ye donustur
    hdiutil convert "${RW_DMG}" \
        -format UDZO \
        -imagekey zlib-level=9 \
        -o "${DMG_PATH}"

    rm -rf "${STAGING_DIR}" "${RW_DMG}"
fi

# Opsiyonel Apple Developer ID DMG imzalama ve noter onayi (NOTARY_PROFILE tanimliysa)
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
NOTARY_PROFILE="${NOTARY_PROFILE:-}"
if [[ "${SIGN_IDENTITY}" != "-" ]]; then
    echo "==> DMG Developer ID ile imzalaniyor (${SIGN_IDENTITY})..."
    codesign --force --timestamp --sign "${SIGN_IDENTITY}" "${DMG_PATH}"
    if [[ -n "${NOTARY_PROFILE}" ]]; then
        echo "==> Apple Notarization gonderiliyor (profil: ${NOTARY_PROFILE})..."
        xcrun notarytool submit "${DMG_PATH}" --keychain-profile "${NOTARY_PROFILE}" --wait
        xcrun stapler staple "${DMG_PATH}"
        xcrun stapler validate "${DMG_PATH}"
    fi
fi

GIT_COMMIT="$(git -C "${ROOT_DIR}" rev-parse --short HEAD 2>/dev/null || echo "unknown")"
SHA256="$(shasum -a 256 "${DMG_PATH}" | awk '{print $1}')"
echo "${SHA256}  ${DMG_NAME}" > "${SHA_PATH}"

echo "==> Surukle-birak Installer DMG hazir: ${DMG_PATH}"
echo "==> Commit  : ${GIT_COMMIT}"
echo "==> SHA-256 : ${SHA256}"
