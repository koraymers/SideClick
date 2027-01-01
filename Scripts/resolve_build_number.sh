#!/usr/bin/env bash
# Resolve a monotonic CFBundleVersion.
# Source of truth is Resources/BUILD_NUMBER.
# AUTO_INCREMENT=1 (DMG-only releases) uses the published build + 1 when the file was not raised.
# Never use GitHub Actions github.run_number as the build version.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_FILE="${ROOT_DIR}/Resources/BUILD_NUMBER"
MIN_EXCLUSIVE=34
REQUIRE_PUBLISHED_CHECK="${REQUIRE_PUBLISHED_CHECK:-0}"
AUTO_INCREMENT="${AUTO_INCREMENT:-0}"

if [[ ! -f "${BUILD_FILE}" ]]; then
    echo "HATA: ${BUILD_FILE} bulunamadi." >&2
    exit 1
fi

COMMITTED="$(tr -d '[:space:]' < "${BUILD_FILE}")"
if [[ ! "${COMMITTED}" =~ ^[0-9]+$ ]]; then
    echo "HATA: Resources/BUILD_NUMBER gecersiz: ${COMMITTED}" >&2
    exit 1
fi

RESOLVED="${BUILD_NUMBER:-${COMMITTED}}"
if [[ ! "${RESOLVED}" =~ ^[0-9]+$ ]]; then
    echo "HATA: BUILD_NUMBER gecersiz: ${RESOLVED}" >&2
    exit 1
fi

if (( RESOLVED <= MIN_EXCLUSIVE )); then
    echo "HATA: BUILD_NUMBER ${RESOLVED} kaynak build 34 uzerinde olmali." >&2
    exit 1
fi

if (( RESOLVED < COMMITTED )); then
    echo "HATA: BUILD_NUMBER ${RESOLVED} committed ${COMMITTED} degerinden kucuk olamaz." >&2
    exit 1
fi

published_build() {
    local owner="${GITHUB_OWNER:-koraymers}"
    local repo="${GITHUB_REPO:-SideClick}"
    local tag version tmp dmg
    tag="$(gh api "repos/${owner}/${repo}/releases/latest" --jq .tag_name)"
    version="${tag#v}"
    tmp="$(mktemp -d)"
    dmg="${tmp}/SideClick-${version}.dmg"
    gh release download "${tag}" --repo "${owner}/${repo}" --pattern "SideClick-${version}.dmg" --dir "${tmp}" >/dev/null
    mkdir -p "${tmp}/mnt"
    hdiutil attach -nobrowse -readonly "${dmg}" -mountpoint "${tmp}/mnt" >/dev/null
    /usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "${tmp}/mnt/SideClick.app/Contents/Info.plist"
    hdiutil detach "${tmp}/mnt" -quiet
    rm -rf "${tmp}"
}

if [[ "${REQUIRE_PUBLISHED_CHECK}" == "1" ]]; then
    if ! command -v gh >/dev/null 2>&1; then
        echo "HATA: Yayinlanan build kontrolu icin gh gerekli." >&2
        exit 1
    fi
    PUBLISHED="$(published_build)"
    if [[ ! "${PUBLISHED}" =~ ^[0-9]+$ ]]; then
        echo "HATA: Yayinlanan CFBundleVersion okunamadi: ${PUBLISHED}" >&2
        exit 1
    fi
    if [[ "${AUTO_INCREMENT}" == "1" ]] && (( RESOLVED <= PUBLISHED )); then
        RESOLVED=$((PUBLISHED + 1))
    fi
    if (( RESOLVED <= PUBLISHED )); then
        echo "HATA: BUILD_NUMBER ${RESOLVED} son yayinlanan build ${PUBLISHED} degerinden buyuk olmali." >&2
        exit 1
    fi
    echo "Yayinlanan CFBundleVersion ${PUBLISHED}; sonraki build ${RESOLVED}." >&2
fi

printf '%s\n' "${RESOLVED}"
