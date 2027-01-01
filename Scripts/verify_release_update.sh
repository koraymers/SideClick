#!/usr/bin/env bash
# Final release check on the files users will download. Needs no private key.
# Usage: Scripts/verify_release_update.sh <SideClick-X.Y.Z.zip> <appcast.xml> <X.Y.Z>
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
[[ $# == 3 && -f "$1" && -f "$2" && "$3" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
    echo "Usage: Scripts/verify_release_update.sh <SideClick-X.Y.Z.zip> <appcast.xml> <X.Y.Z>" >&2
    exit 2
}
ARCHIVE="$1" APPCAST="$2" VERSION="$3"
URL="https://github.com/${GITHUB_OWNER:-koraymers}/${GITHUB_REPO:-SideClick}/releases/download/v${VERSION}/SideClick-${VERSION}.zip"
[[ "$(basename "${ARCHIVE}")" == "SideClick-${VERSION}.zip" ]] || { echo "FAIL: unexpected archive name" >&2; exit 1; }

WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"' EXIT
ditto -x -k "${ARCHIVE}" "${WORK}"
APP="${WORK}/SideClick.app"
"${ROOT_DIR}/Scripts/verify_sparkle_bundle.sh" "${APP}"
[[ "$(plutil -extract CFBundleShortVersionString raw "${APP}/Contents/Info.plist")" == "${VERSION}" ]] || {
    echo "FAIL: the archived app is not version ${VERSION}" >&2
    exit 1
}
swift "${ROOT_DIR}/Scripts/verify_update_signatures.swift" "${APP}" "${ARCHIVE}" "${APPCAST}" "${URL}"
