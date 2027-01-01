#!/usr/bin/env bash
# Fetch and verify the official Sparkle 2.11.2 distribution.
# Claude owns app dependency wiring. This script only prepares packaging inputs.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SPARKLE_VERSION="2.11.2"
SPARKLE_SHA256="5bf1bedbee125ed4de7fa2499969976ba5bd8e2a5bd0c2e3a6ad8757178ac528"
CACHE_DIR="${SPARKLE_CACHE_DIR:-${ROOT_DIR}/.sparkle/${SPARKLE_VERSION}}"
ARCHIVE="${CACHE_DIR}/Sparkle-${SPARKLE_VERSION}.tar.xz"
DIST_URL="https://github.com/sparkle-project/Sparkle/releases/download/${SPARKLE_VERSION}/Sparkle-${SPARKLE_VERSION}.tar.xz"

mkdir -p "${CACHE_DIR}"

if [[ ! -f "${ARCHIVE}" ]]; then
    echo "==> Sparkle ${SPARKLE_VERSION} indiriliyor..."
    curl -fsSL -o "${ARCHIVE}.partial" "${DIST_URL}"
    mv "${ARCHIVE}.partial" "${ARCHIVE}"
fi

ACTUAL="$(shasum -a 256 "${ARCHIVE}" | awk '{print $1}')"
if [[ "${ACTUAL}" != "${SPARKLE_SHA256}" ]]; then
    echo "HATA: Sparkle arsiv SHA-256 uyusmuyor." >&2
    echo "beklenen: ${SPARKLE_SHA256}" >&2
    echo "alinan  : ${ACTUAL}" >&2
    exit 1
fi

if [[ ! -d "${CACHE_DIR}/Sparkle.framework" || ! -x "${CACHE_DIR}/bin/generate_appcast" ]]; then
    echo "==> Sparkle ${SPARKLE_VERSION} cikartiliyor..."
    tar -xf "${ARCHIVE}" -C "${CACHE_DIR}"
fi

FRAMEWORK="${CACHE_DIR}/Sparkle.framework"
for required in \
    "${FRAMEWORK}/Versions/B/Sparkle" \
    "${FRAMEWORK}/Versions/B/Autoupdate" \
    "${FRAMEWORK}/Versions/B/Updater.app" \
    "${CACHE_DIR}/bin/generate_appcast" \
    "${CACHE_DIR}/bin/sign_update"
do
    if [[ ! -e "${required}" ]]; then
        echo "HATA: Sparkle bileseni eksik: ${required}" >&2
        exit 1
    fi
done

echo "SPARKLE_FRAMEWORK=${FRAMEWORK}"
echo "SPARKLE_TOOLS=${CACHE_DIR}/bin"
echo "==> Sparkle ${SPARKLE_VERSION} hazir."
