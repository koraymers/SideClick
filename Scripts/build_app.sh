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
SIDECLICK_SPARKLE="${SIDECLICK_SPARKLE:-0}"
REQUIRE_PRODUCTION_CONFIG="${REQUIRE_PRODUCTION_CONFIG:-0}"

# Sparkle acikca secilir: 0 = yalnizca DMG, 1 = uygulama ici guncelleme. Yanlis bir deger sessizce Sparkle'siz derlemeye donusmemeli.
if [[ "${SIDECLICK_SPARKLE}" != "0" && "${SIDECLICK_SPARKLE}" != "1" ]]; then
    echo "HATA: SIDECLICK_SPARKLE 0 veya 1 olmali: ${SIDECLICK_SPARKLE}" >&2
    exit 1
fi
if [[ "${SIDECLICK_SPARKLE}" == "0" && -n "${SPARKLE_PUBLIC_ED_KEY:-}" ]]; then
    echo "HATA: SPARKLE_PUBLIC_ED_KEY verildi ama SIDECLICK_SPARKLE=1 degil." >&2
    exit 1
fi
# REQUIRE_PRODUCTION_CONFIG=1 yalnizca Sparkle yayinlari icindir; DMG yayini sertifika gerektirmez.
if [[ "${REQUIRE_PRODUCTION_CONFIG}" == "1" && -z "${SPARKLE_PUBLIC_ED_KEY:-}" ]]; then
    echo "HATA: Uretim yapilandirmasi SPARKLE_PUBLIC_ED_KEY olmadan devam edemez." >&2
    exit 1
fi
# Ad-hoc imza her derlemede degisir; guncellemeden sonra kullanicinin verdigi izinler kaybolur.
if [[ "${REQUIRE_PRODUCTION_CONFIG}" == "1" && "${SIGN_IDENTITY}" == "-" ]]; then
    echo "HATA: Uretim derlemesi sabit bir SIGN_IDENTITY gerektirir (ad-hoc imza kabul edilmez)." >&2
    exit 1
fi
if [[ "${REQUIRE_PRODUCTION_CONFIG}" == "1" && "${SIDECLICK_SPARKLE}" != "1" ]]; then
    echo "HATA: Uretim derlemesi SIDECLICK_SPARKLE=1 gerektirir." >&2
    exit 1
fi

echo "==> SideClick ${VERSION} (${BUILD_NUMBER}) derleniyor (arm64)..."
if [[ "${SIDECLICK_SPARKLE}" == "1" ]]; then
    "${ROOT_DIR}/Scripts/prepare_sparkle.sh"
fi

# SIDECLICK_SPARKLE must be set for every swift build call, including --show-bin-path.
export SIDECLICK_SPARKLE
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
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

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
    KEY_BYTES="$(printf '%s' "${SPARKLE_PUBLIC_ED_KEY}" | base64 -D 2>/dev/null | wc -c | tr -d ' ')"
    if [[ "${KEY_BYTES}" != "32" ]]; then
        echo "HATA: SPARKLE_PUBLIC_ED_KEY gecersiz." >&2
        exit 1
    fi
    /usr/libexec/PlistBuddy -c "Set :SUPublicEDKey \"${SPARKLE_PUBLIC_ED_KEY}\"" "${CONTENTS_DIR}/Info.plist"
elif [[ "${REQUIRE_PRODUCTION_CONFIG}" == "1" ]]; then
    echo "HATA: Uretim yapilandirmasi SPARKLE_PUBLIC_ED_KEY olmadan devam edemez." >&2
    exit 1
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

if [[ "${SIDECLICK_SPARKLE}" == "1" ]]; then
    "${ROOT_DIR}/Scripts/stage_sparkle.sh" "${APP_BUNDLE}"
fi

# Kod imzalama: Autoupdate, Updater.app, sonra host. --deep ile imza yok.
echo "==> Kod imzalaniyor (kimlik: ${SIGN_IDENTITY})..."
SIGN_IDENTITY="${SIGN_IDENTITY}" "${ROOT_DIR}/Scripts/sign_app_bundle.sh" "${APP_BUNDLE}"

if [[ "${SIDECLICK_SPARKLE}" == "1" ]]; then
    if [[ "${REQUIRE_PRODUCTION_CONFIG}" == "1" ]]; then
        "${ROOT_DIR}/Scripts/verify_sparkle_bundle.sh" "${APP_BUNDLE}"
    else
        "${ROOT_DIR}/Scripts/verify_sparkle_bundle.sh" "${APP_BUNDLE}" --allow-unconfigured
    fi
elif [[ -e "${MACOS_DIR}/Autoupdate" || -e "${MACOS_DIR}/Updater.app" ]] || grep -aq SPUUpdater "${MACOS_DIR}/${APP_NAME}"; then
    echo "HATA: Sparkle'siz derleme Sparkle parcalari iceriyor." >&2
    exit 1
fi

echo "==> Hazir: ${APP_BUNDLE}"
