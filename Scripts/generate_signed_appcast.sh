#!/usr/bin/env bash
# Generate a signed Sparkle appcast for one update archive.
# Private key is read from SPARKLE_ED25519_PRIVATE_KEY or SPARKLE_ED_KEY_FILE.
# Never print the private key.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ARCHIVES_DIR="${1:?Kullanim: generate_signed_appcast.sh <archives-dir> <version>}"
VERSION="${2:?Kullanim: generate_signed_appcast.sh <archives-dir> <version>}"
GITHUB_OWNER="${GITHUB_OWNER:-koraymers}"
GITHUB_REPO="${GITHUB_REPO:-SideClick}"
DOWNLOAD_PREFIX="https://github.com/${GITHUB_OWNER}/${GITHUB_REPO}/releases/download/v${VERSION}/"

if [[ ! "${VERSION}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "HATA: Gecersiz VERSION: ${VERSION}" >&2
    exit 1
fi

"${ROOT_DIR}/Scripts/prepare_sparkle.sh" --check >/dev/null
SPARKLE_TOOLS="${ROOT_DIR}/Dependencies/Sparkle/artifacts/bin"
GENERATE_APPCAST="${SPARKLE_TOOLS}/generate_appcast"
SIGN_UPDATE="${SPARKLE_TOOLS}/sign_update"

if [[ ! -x "${GENERATE_APPCAST}" || ! -x "${SIGN_UPDATE}" ]]; then
    echo "HATA: Sparkle araclari bulunamadi." >&2
    exit 1
fi

ARCHIVE_COUNT="$(find "${ARCHIVES_DIR}" -maxdepth 1 -name '*.zip' | wc -l | tr -d ' ')"
if [[ "${ARCHIVE_COUNT}" != "1" ]]; then
    echo "HATA: Appcast klasorunde tam bir zip olmali. generate_appcast ayni surum icin iki arsivi reddeder." >&2
    exit 1
fi

KEY_ARGS=()
TMP_KEY=""
VERIFIED=0
cleanup() {
    # Dogrulanmamis bir appcast geride kalmasin.
    [[ "${VERIFIED}" == "1" ]] || rm -f "${ARCHIVES_DIR}/appcast.xml"
    if [[ -n "${TMP_KEY}" && -f "${TMP_KEY}" ]]; then
        rm -f "${TMP_KEY}"
    fi
}
trap cleanup EXIT

if [[ -n "${SPARKLE_ED_KEY_FILE:-}" ]]; then
    KEY_ARGS=(--ed-key-file "${SPARKLE_ED_KEY_FILE}")
elif [[ -n "${SPARKLE_ED25519_PRIVATE_KEY:-}" ]]; then
    TMP_KEY="$(mktemp)"
    chmod 600 "${TMP_KEY}"
    printf '%s' "${SPARKLE_ED25519_PRIVATE_KEY}" > "${TMP_KEY}"
    KEY_ARGS=(--ed-key-file "${TMP_KEY}")
else
    echo "HATA: Sparkle ozel anahtari yok. Uretim anahtari bu ortamda olusturulmaz." >&2
    exit 1
fi

"${GENERATE_APPCAST}" \
    "${KEY_ARGS[@]}" \
    --download-url-prefix "${DOWNLOAD_PREFIX}" \
    --link "https://github.com/${GITHUB_OWNER}/${GITHUB_REPO}" \
    --maximum-deltas 0 \
    --maximum-versions 3 \
    -o "${ARCHIVES_DIR}/appcast.xml" \
    "${ARCHIVES_DIR}"

if ! grep -q 'sparkle-signatures' "${ARCHIVES_DIR}/appcast.xml"; then
    echo "HATA: appcast.xml imza blogu yok. SURequireSignedFeed icin imzali feed gerekli." >&2
    exit 1
fi
if ! grep -q 'sparkle:edSignature' "${ARCHIVES_DIR}/appcast.xml"; then
    echo "HATA: arsiv EdDSA imzasi yok." >&2
    exit 1
fi
if ! grep -q "${DOWNLOAD_PREFIX}" "${ARCHIVES_DIR}/appcast.xml"; then
    echo "HATA: enclosure URL surumlu GitHub Release yolunu kullanmiyor." >&2
    exit 1
fi
if ! grep -q 'sparkle:bundleIdentifier>com.sideclick.app<' "${ARCHIVES_DIR}/appcast.xml"; then
    echo "HATA: appcast.xml sparkle:bundleIdentifier icermiyor." >&2
    exit 1
fi

"${SIGN_UPDATE}" --verify "${KEY_ARGS[@]}" "${ARCHIVES_DIR}/appcast.xml"

ARCHIVE_PATH="$(find "${ARCHIVES_DIR}" -maxdepth 1 -name '*.zip' | head -n 1)"
SIG="$(python3 - "${ARCHIVES_DIR}/appcast.xml" <<'PY'
import sys, xml.etree.ElementTree as ET
root = ET.parse(sys.argv[1]).getroot()
enc = root.find(".//enclosure")
if enc is None:
    raise SystemExit("enclosure yok")
sig = None
for key, value in enc.attrib.items():
    if key.endswith("edSignature"):
        sig = value
        break
if not sig:
    raise SystemExit("edSignature yok")
print(sig)
PY
)"
"${SIGN_UPDATE}" --verify "${KEY_ARGS[@]}" "${ARCHIVE_PATH}" "${SIG}"

# Ozel anahtarla kontrol yetmez: kullanicidaki uygulamanin icindeki acik anahtarla da dogrula.
"${ROOT_DIR}/Scripts/verify_release_update.sh" "${ARCHIVE_PATH}" "${ARCHIVES_DIR}/appcast.xml" "${VERSION}"
VERIFIED=1

echo "==> Imzali appcast hazir: ${ARCHIVES_DIR}/appcast.xml"
