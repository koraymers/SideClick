#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="SideClick"
VERSION="${VERSION:-2.3.0}"
BUILD_NUMBER="$("${ROOT_DIR}/Scripts/resolve_build_number.sh")"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
DIST_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"
FRAMEWORKS_DIR="${CONTENTS_DIR}/Frameworks"
REQUIRE_SPARKLE="${REQUIRE_SPARKLE:-0}"

echo "==> SideClick ${VERSION} (${BUILD_NUMBER}) derleniyor (arm64)..."
swift build \
    --disable-sandbox \
    --package-path "${ROOT_DIR}" \
    -c release \
    --arch arm64

BIN_DIR="$(swift build --disable-sandbox --package-path "${ROOT_DIR}" -c release --arch arm64 --show-bin-path)"
BIN_PATH="${BIN_DIR}/${APP_NAME}"
if [[ ! -f "${BIN_PATH}" ]]; then
    BIN_PATH="${ROOT_DIR}/.build/arm64-apple-macosx/release/${APP_NAME}"
fi
if [[ ! -f "${BIN_PATH}" ]]; then
    BIN_PATH="${ROOT_DIR}/.build/release/${APP_NAME}"
fi

if [[ ! -f "${BIN_PATH}" ]]; then
    echo "HATA: Derlenmis binary bulunamadi: ${BIN_PATH}" >&2
    exit 1
fi

echo "==> Kullanilan binary: ${BIN_PATH}"
echo "==> .app paketi olusturuluyor: ${APP_BUNDLE}"
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}" "${FRAMEWORKS_DIR}"

cp "${BIN_PATH}" "${MACOS_DIR}/${APP_NAME}"
chmod +x "${MACOS_DIR}/${APP_NAME}"

# Kopyalanan binary'nin guncel oldugunu ve Pencere Yoneticisi icerdigini dogrula
cmp -s "${BIN_PATH}" "${MACOS_DIR}/${APP_NAME}" || {
    echo "HATA: Kopyalanan binary kaynak ile eslesmiyor!" >&2
    exit 1
}
python3 -c '
import sys
data = open(sys.argv[1], "rb").read()
required = ["Pencere Yöneticisi".encode("utf-8"), b"Window Manager"]
missing = [r for r in required if r not in data]
if missing:
    sys.stderr.write(f"HATA: Paketlenen binary guncel ozellikleri icermiyor: {missing}\n")
    sys.exit(1)
' "${MACOS_DIR}/${APP_NAME}"

# Info.plist kopyala ve surum bilgilerini guncelle
if [[ ! "${VERSION}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || [[ ! "${BUILD_NUMBER}" =~ ^[0-9]+$ ]]; then
    echo "HATA: Gecersiz VERSION (${VERSION}) veya BUILD_NUMBER (${BUILD_NUMBER})" >&2
    exit 1
fi
cp "${ROOT_DIR}/Resources/Info.plist" "${CONTENTS_DIR}/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString \"${VERSION}\"" "${CONTENTS_DIR}/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion \"${BUILD_NUMBER}\"" "${CONTENTS_DIR}/Info.plist"
if [[ -n "${SPARKLE_PUBLIC_ED_KEY:-}" ]]; then
    /usr/libexec/PlistBuddy -c "Set :SUPublicEDKey \"${SPARKLE_PUBLIC_ED_KEY}\"" "${CONTENTS_DIR}/Info.plist"
fi

# Baslangic sablonlarini paket icine kopyala (Resources/Templates)
if [[ -d "${ROOT_DIR}/Resources/Templates" ]]; then
    mkdir -p "${RESOURCES_DIR}/Templates"
    cp -R "${ROOT_DIR}/Resources/Templates/." "${RESOURCES_DIR}/Templates/"
fi

# Logitech marka logosunu paket icine kopyala
if [[ -f "${ROOT_DIR}/Resources/logitech-logo.png" ]]; then
    cp "${ROOT_DIR}/Resources/logitech-logo.png" "${RESOURCES_DIR}/logitech-logo.png"
fi

# AppleScript sozlugunu paket icine kopyala (SideClick.sdef)
if [[ -f "${ROOT_DIR}/Resources/SideClick.sdef" ]]; then
    cp "${ROOT_DIR}/Resources/SideClick.sdef" "${RESOURCES_DIR}/SideClick.sdef"
fi

# SPM kaynak paketlerini kopyala (orn. PermissionFlow_PermissionFlow.bundle)
BUILD_OUT_DIR="$(dirname "${BIN_PATH}")"
for bundle in "${BUILD_OUT_DIR}"/*.bundle; do
    if [[ -d "${bundle}" ]]; then
        cp -R "${bundle}" "${RESOURCES_DIR}/"
    fi
done

# Menu Bar template ikonlarini paket icine kopyala
for mb in "${ROOT_DIR}/Resources"/MenuBarIcon*.png; do
    if [[ -f "${mb}" ]]; then
        cp "${mb}" "${RESOURCES_DIR}/$(basename "${mb}")"
    fi
done

# Uygulama ikonu: Hazir AppIcon.icns varsa kullan, yoksa uret
if [[ -f "${ROOT_DIR}/Resources/AppIcon.icns" ]]; then
    echo "==> Uygulama ikonu (Resources/AppIcon.icns) kopyalaniyor..."
    cp "${ROOT_DIR}/Resources/AppIcon.icns" "${RESOURCES_DIR}/AppIcon.icns"
else
    echo "==> Uygulama ikonu (AppIcon.icns) uretiliyor..."
    swift "${ROOT_DIR}/Resources/generate_icon.swift" "${RESOURCES_DIR}/AppIcon.icns"
fi

embed_sparkle() {
    local source_framework="$1"
    echo "==> Sparkle.framework gomuluyor: ${source_framework}"
    rm -rf "${FRAMEWORKS_DIR}/Sparkle.framework"
    ditto "${source_framework}" "${FRAMEWORKS_DIR}/Sparkle.framework"
    for required in \
        "${FRAMEWORKS_DIR}/Sparkle.framework/Versions/B/Autoupdate" \
        "${FRAMEWORKS_DIR}/Sparkle.framework/Versions/B/Updater.app" \
        "${FRAMEWORKS_DIR}/Sparkle.framework/Versions/B/Resources"
    do
        if [[ ! -e "${required}" ]]; then
            echo "HATA: Sparkle bileseni eksik: ${required}" >&2
            exit 1
        fi
    done
}

SPARKLE_FRAMEWORK_PATH="${SPARKLE_FRAMEWORK_PATH:-}"
if [[ -z "${SPARKLE_FRAMEWORK_PATH}" && -d "${ROOT_DIR}/Vendor/Sparkle.framework" ]]; then
    SPARKLE_FRAMEWORK_PATH="${ROOT_DIR}/Vendor/Sparkle.framework"
fi
if [[ -z "${SPARKLE_FRAMEWORK_PATH}" && "${REQUIRE_SPARKLE}" == "1" ]]; then
    PREPARE_OUT="$("${ROOT_DIR}/Scripts/prepare_sparkle.sh")"
    SPARKLE_FRAMEWORK_PATH="$(printf '%s\n' "${PREPARE_OUT}" | awk -F= '/^SPARKLE_FRAMEWORK=/{print $2}')"
fi
if [[ -n "${SPARKLE_FRAMEWORK_PATH}" ]]; then
    embed_sparkle "${SPARKLE_FRAMEWORK_PATH}"
elif [[ "${REQUIRE_SPARKLE}" == "1" ]]; then
    echo "HATA: Sparkle.framework bulunamadi." >&2
    exit 1
else
    rmdir "${FRAMEWORKS_DIR}" 2>/dev/null || true
fi

if [[ -d "${FRAMEWORKS_DIR}/Sparkle.framework" ]]; then
    if ! otool -l "${MACOS_DIR}/${APP_NAME}" | grep -q '@executable_path/../Frameworks'; then
        install_name_tool -add_rpath '@executable_path/../Frameworks' "${MACOS_DIR}/${APP_NAME}"
    fi
fi

# Kod imzalama: ic ice bilesenler icerden disariya imzalanir. --deep ile imza yok.
echo "==> Kod imzalaniyor (kimlik: ${SIGN_IDENTITY})..."
SIGN_IDENTITY="${SIGN_IDENTITY}" "${ROOT_DIR}/Scripts/sign_app_bundle.sh" "${APP_BUNDLE}"

echo "==> Hazir: ${APP_BUNDLE}"
