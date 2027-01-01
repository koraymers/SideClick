#!/usr/bin/env bash
# Inside-out Hardened Runtime signing. Never use --deep to sign.
set -euo pipefail

APP_BUNDLE="${1:?Kullanim: sign_app_bundle.sh <SideClick.app>}"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"

if [[ ! -d "${APP_BUNDLE}" ]]; then
    echo "HATA: App bundle yok: ${APP_BUNDLE}" >&2
    exit 1
fi

sign_item() {
    local target="$1"
    shift
    if [[ "${SIGN_IDENTITY}" == "-" ]]; then
        codesign --force --options runtime --sign - "$@" "${target}"
    else
        codesign --force --options runtime --timestamp --sign "${SIGN_IDENTITY}" "$@" "${target}"
    fi
}

require_runtime() {
    local target="$1"
    local info
    info="$(codesign -dv --verbose=4 "${target}" 2>&1 || true)"
    if ! grep -q "runtime" <<<"${info}"; then
        echo "HATA: Hardened Runtime yok: ${target}" >&2
        echo "${info}" >&2
        exit 1
    fi
}

FRAMEWORK="${APP_BUNDLE}/Contents/Frameworks/Sparkle.framework"
if [[ -d "${FRAMEWORK}" ]]; then
    XPC_DIR="${FRAMEWORK}/Versions/B/XPCServices"
    if [[ -d "${XPC_DIR}/Installer.xpc" ]]; then
        sign_item "${XPC_DIR}/Installer.xpc"
    fi
    if [[ -d "${XPC_DIR}/Downloader.xpc" ]]; then
        sign_item "${XPC_DIR}/Downloader.xpc" --preserve-metadata=entitlements
    fi
    if [[ -e "${FRAMEWORK}/Versions/B/Autoupdate" ]]; then
        sign_item "${FRAMEWORK}/Versions/B/Autoupdate"
    fi
    if [[ -d "${FRAMEWORK}/Versions/B/Updater.app" ]]; then
        sign_item "${FRAMEWORK}/Versions/B/Updater.app"
    fi
    sign_item "${FRAMEWORK}"
fi

# Sign nested resource bundles before the outer app.
if [[ -d "${APP_BUNDLE}/Contents/Resources" ]]; then
    while IFS= read -r -d '' bundle; do
        sign_item "${bundle}"
    done < <(find "${APP_BUNDLE}/Contents/Resources" -name "*.bundle" -type d -print0)
fi

sign_item "${APP_BUNDLE}/Contents/MacOS/SideClick"
sign_item "${APP_BUNDLE}"

echo "==> Imza dogrulaniyor..."
codesign --verify --deep --strict "${APP_BUNDLE}"
require_runtime "${APP_BUNDLE}"
require_runtime "${APP_BUNDLE}/Contents/MacOS/SideClick"

if [[ -d "${FRAMEWORK}" ]]; then
    require_runtime "${FRAMEWORK}"
    require_runtime "${FRAMEWORK}/Versions/B/Autoupdate"
    require_runtime "${FRAMEWORK}/Versions/B/Updater.app"
    codesign --verify --strict "${FRAMEWORK}/Versions/B/Autoupdate"
    codesign --verify --deep --strict "${FRAMEWORK}/Versions/B/Updater.app"
fi

echo "==> Imza ve runtime bayraklari dogrulandi."
