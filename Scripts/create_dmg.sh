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
VERSION="${VERSION:-${PLIST_VERSION:-2.3.0}}"
BUILD_NUMBER="${BUILD_NUMBER:-${PLIST_BUILD:-}}"
if [[ -z "${BUILD_NUMBER}" ]]; then
    BUILD_NUMBER="$("${ROOT_DIR}/Scripts/resolve_build_number.sh")"
fi
DMG_NAME="${APP_NAME}-${VERSION}.dmg"
DMG_PATH="${DIST_DIR}/${DMG_NAME}"
SHA_PATH="${DMG_PATH}.sha256"
BG_IMAGE="${ROOT_DIR}/Resources/dmg-background.png"
VOL_NAME="${APP_NAME} ${VERSION} (${BUILD_NUMBER})"

STAGING_DIR="${DIST_DIR}/dmg-staging"
RW_DMG="${DIST_DIR}/${APP_NAME}-temp-rw.dmg"
BG_TMP_DIR="${DIST_DIR}/dmg-bg-tmp"
BG_1X="${BG_TMP_DIR}/background-1x.png"
BG_2X="${BG_TMP_DIR}/background-2x.png"
BG_TIFF="${BG_TMP_DIR}/background.tiff"
MOUNT_DIR=""
DEVICE=""
# finder: duzenli kurulum penceresi (yayin). plain: Finder gerektirmez; kilitli ekran ve staging icin.
DMG_LAYOUT="${DMG_LAYOUT:-finder}"
if [[ "${DMG_LAYOUT}" != "finder" && "${DMG_LAYOUT}" != "plain" ]]; then
    echo "HATA: DMG_LAYOUT finder veya plain olmali: ${DMG_LAYOUT}" >&2
    exit 1
fi

cleanup() {
    if [[ -n "${MOUNT_DIR}" ]] && mount | grep -Fq "on ${MOUNT_DIR} "; then
        hdiutil detach "${DEVICE:-${MOUNT_DIR}}" -quiet || hdiutil detach "${MOUNT_DIR}" -force || true
    fi
    rm -rf "${STAGING_DIR}" "${RW_DMG}" "${BG_TMP_DIR}"
}
trap cleanup EXIT

if [[ ! -d "${APP_BUNDLE}" ]]; then
    echo "HATA: ${APP_BUNDLE} bulunamadi. Once Scripts/build_app.sh calistirin." >&2
    exit 1
fi

if [[ ! -f "${BG_IMAGE}" ]]; then
    echo "HATA: DMG arka plan gorseli bulunamadi: ${BG_IMAGE}" >&2
    exit 1
fi

rm -rf "${DMG_PATH}" "${SHA_PATH}" "${BG_TMP_DIR}"
mkdir -p "${BG_TMP_DIR}"

# Cok cozunurluklu HiDPI TIFF (660x412 @1x + 1320x824 @2x) olustur;
# boylece Finder arka plani hem Retina hem standart ekranlarda tam pencereye oturtur.
echo "==> Cok cozunurluklu HiDPI DMG arka plani hazirlaniyor..."
cp "${BG_IMAGE}" "${BG_2X}"
sips -s dpiWidth 144 -s dpiHeight 144 "${BG_2X}" >/dev/null
cp "${BG_IMAGE}" "${BG_1X}"
sips -z 412 660 -s dpiWidth 72 -s dpiHeight 72 "${BG_1X}" >/dev/null
tiffutil -cathidpicheck "${BG_1X}" "${BG_2X}" -out "${BG_TIFF}" >/dev/null

if [[ "${DMG_LAYOUT}" == "plain" ]]; then
    echo "==> Finder duzeni olmadan DMG olusturuluyor (DMG_LAYOUT=plain)..."
    rm -rf "${STAGING_DIR}"
    mkdir -p "${STAGING_DIR}"
    ditto "${APP_BUNDLE}" "${STAGING_DIR}/${APP_NAME}.app"
    ln -s /Applications "${STAGING_DIR}/Applications"
    hdiutil create -volname "${VOL_NAME}" -srcfolder "${STAGING_DIR}" -fs HFS+ -format UDZO -imagekey zlib-level=9 -ov "${DMG_PATH}"
    hdiutil verify -quiet "${DMG_PATH}"
elif command -v create-dmg >/dev/null 2>&1; then
    echo "==> create-dmg ile surukle-birak DMG kurulum paketi olusturuluyor..."
    rm -rf "${STAGING_DIR}"
    mkdir -p "${STAGING_DIR}"
    ditto "${APP_BUNDLE}" "${STAGING_DIR}/${APP_NAME}.app"
    create-dmg \
        --volname "${VOL_NAME}" \
        --volicon "${APP_BUNDLE}/Contents/Resources/AppIcon.icns" \
        --background "${BG_TIFF}" \
        --window-pos 220 140 \
        --window-size 660 440 \
        --icon-size 112 \
        --text-size 13 \
        --icon "${APP_NAME}.app" 150 192 \
        --hide-extension "${APP_NAME}.app" \
        --app-drop-link 486 192 \
        --no-internet-enable \
        "${DMG_PATH}" \
        "${STAGING_DIR}"
else
    echo "==> Yerel macOS Finder duzenli (surukle-birak) DMG kurulum paketi olusturuluyor..."
    # Finder yanit vermiyorsa (orn. ekran kilitli) 120 sn beklemek yerine basta ve acik bir mesajla dur.
    if ! osascript -e 'with timeout of 20 seconds' -e 'tell application "Finder" to get name of startup disk' -e 'end timeout' >/dev/null; then
        echo "HATA: Finder yanit vermiyor. Ekran kilidini acip tekrar deneyin veya staging icin DMG_LAYOUT=plain kullanin." >&2
        exit 1
    fi
    rm -rf "${STAGING_DIR}" "${RW_DMG}"
    mkdir -p "${STAGING_DIR}/.background"

    ditto "${APP_BUNDLE}" "${STAGING_DIR}/${APP_NAME}.app"
    ln -s /Applications "${STAGING_DIR}/Applications"
    cp "${BG_TIFF}" "${STAGING_DIR}/.background/background.tiff"

    # Disk hacim ikonu (.VolumeIcon.icns)
    if [[ -f "${APP_BUNDLE}/Contents/Resources/AppIcon.icns" ]]; then
        cp "${APP_BUNDLE}/Contents/Resources/AppIcon.icns" "${STAGING_DIR}/.VolumeIcon.icns"
    fi

    # .DS_Store yazimi icin bol bos alan birak (+32 MB)
    STAGING_KB="$(du -sk "${STAGING_DIR}" | awk '{print $1}')"
    DMG_SIZE_MB="$(( (STAGING_KB + 1023) / 1024 + 32 ))"

    # 1) Okunabilir/yazilabilir gecici DMG olustur
    hdiutil create \
        -volname "${VOL_NAME}" \
        -srcfolder "${STAGING_DIR}" \
        -size "${DMG_SIZE_MB}m" \
        -ov \
        -format UDRW \
        -fs HFS+ \
        "${RW_DMG}"

    # 2) Gecici DMG'yi bagla ve Finder gorunum duzenini (.DS_Store) isle
    ATTACH_OUTPUT="$(hdiutil attach -readwrite -noverify -noautoopen "${RW_DMG}")"
    MOUNT_DIR="$(echo "${ATTACH_OUTPUT}" | awk -F'\t' '/\/Volumes\// {print $NF; exit}')"
    DEVICE="$(echo "${ATTACH_OUTPUT}" | awk '/^\/dev\// {print $1; exit}')"

    if [[ -z "${MOUNT_DIR}" ]]; then
        echo "HATA: Gecici DMG baglanamadi (MOUNT_DIR bos)." >&2
        exit 1
    fi

    # Arka plan dosyasinin Finder icin erisilebilir oldugundan emin ol
    for _ in $(seq 1 10); do
        if [[ -f "${MOUNT_DIR}/.background/background.tiff" ]]; then
            break
        fi
        sleep 0.5
    done
    if [[ ! -f "${MOUNT_DIR}/.background/background.tiff" ]]; then
        echo "HATA: Bagli DMG icinde arka plan dosyasi bulunamadi: ${MOUNT_DIR}/.background/background.tiff" >&2
        exit 1
    fi

    # Finder pencere boyutunu, arka plani ve ikon konumlarini tam POSIX yoluyla yaz.
    # (disk "${VOL_NAME}" ayni isimde baska bir DMG bagliysa cakisabilir!)
    osascript <<EOF
set dmgAlias to POSIX file "${MOUNT_DIR}" as alias
set bgAlias to POSIX file "${MOUNT_DIR}/.background/background.tiff" as alias
tell application "Finder"
    set dmgItem to item dmgAlias
    open dmgItem
    set win to container window of dmgItem
    set current view of win to icon view
    set toolbar visible of win to false
    set statusbar visible of win to false
    try
        set pathbar visible of win to false
    end try
    set the bounds of win to {220, 140, 880, 580}
    set viewOptions to the icon view options of win
    set arrangement of viewOptions to not arranged
    set icon size of viewOptions to 112
    set text size of viewOptions to 13
    set background picture of viewOptions to bgAlias
    set position of item "${APP_NAME}.app" of win to {150, 192}
    set position of item "Applications" of win to {486, 192}
    update dmgItem without registering applications
    close win
    open dmgItem
    delay 2
    close container window of dmgItem
end tell
EOF

    # Finder'in .DS_Store dosyasini diske yazmasini bekle
    DS_STORE_PATH="${MOUNT_DIR}/.DS_Store"
    for _ in $(seq 1 15); do
        if [[ -s "${DS_STORE_PATH}" ]]; then
            break
        fi
        sleep 1
    done
    if [[ ! -s "${DS_STORE_PATH}" ]]; then
        echo "HATA: Finder .DS_Store dosyasini olusturamadi: ${DS_STORE_PATH}" >&2
        exit 1
    fi

    # .DS_Store iceriginde Bud1 basligi, icvp, bwsp, Iloc ve arka plan referansi oldugunu dogrula
    python3 - "${DS_STORE_PATH}" <<'PY'
import sys

path = sys.argv[1]
with open(path, "rb") as f:
    data = f.read()

if data[4:8] != b"Bud1":
    print(f"HATA: Gecersiz .DS_Store sihirli basligi: {data[:8]!r}", file=sys.stderr)
    sys.exit(1)

required = [b"icvp", b"bwsp", b"Iloc"]
missing = [tok.decode() for tok in required if tok not in data]
if missing:
    print(f"HATA: .DS_Store icinde eksik kayitlar: {missing}", file=sys.stderr)
    sys.exit(1)

bg_tokens = [b"backgroundImageAlias", b"backgroundImageBookmark", b"pBBk", b"BKGD"]
if not any(tok in data for tok in bg_tokens):
    print("HATA: .DS_Store icinde arka plan goruntusu referansi bulunamadi.", file=sys.stderr)
    sys.exit(1)

print(f"==> .DS_Store dogrulandi ({len(data)} bayt).")
PY

    # .DS_Store yazildiktan SONRA arka plan klasorunu ve disk ikonunu gizle
    chflags hidden "${MOUNT_DIR}/.background" "${MOUNT_DIR}/.background/background.tiff" || true
    if [[ -f "${MOUNT_DIR}/.VolumeIcon.icns" ]]; then
        chflags hidden "${MOUNT_DIR}/.VolumeIcon.icns" || true
    fi
    if command -v SetFile >/dev/null 2>&1; then
        SetFile -a C "${MOUNT_DIR}" || true
        SetFile -a V "${MOUNT_DIR}/.background" "${MOUNT_DIR}/.background/background.tiff" || true
        if [[ -f "${MOUNT_DIR}/.VolumeIcon.icns" ]]; then
            SetFile -a V "${MOUNT_DIR}/.VolumeIcon.icns" || true
        fi
    fi

    sync
    hdiutil detach "${DEVICE}" -quiet || hdiutil detach "${MOUNT_DIR}" -force
    MOUNT_DIR=""
    DEVICE=""

    # 3) Sikistirilmis nihai UDZO DMG'ye donustur
    hdiutil convert "${RW_DMG}" \
        -format UDZO \
        -imagekey zlib-level=9 \
        -o "${DMG_PATH}"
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
