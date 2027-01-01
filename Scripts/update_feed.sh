#!/usr/bin/env bash
# Keeps in-app updates working when a release is made without them.
#
# Installed copies read appcast.xml from the LATEST release. If that release has none, their update check fails.
# A DMG-only release therefore carries the feed of the newest Sparkle release along unchanged. Nothing is re-signed and no private key is needed.
#
#   update_feed.sh keep <dir>             Save the newest Sparkle release's feed as <dir>/appcast.xml after verifying it (macOS).
#   update_feed.sh guard <X.Y.Z> <dir>    Just before publishing a DMG-only release: refuse if it would break the feed.
#   update_feed.sh check                  Fail if the latest published release lacks that feed or has an older one.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO="${GITHUB_OWNER:-koraymers}/${GITHUB_REPO:-SideClick}"
HELP="See \"Keeping the update feed\" in docs/RELEASE.md."
die() { echo "FAIL: $*" >&2; exit 1; }
usage() { sed -n 's/^#   \(update_feed.sh.*\)/\1/p' "${BASH_SOURCE[0]}" >&2; exit 2; }

WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"' EXIT

# One line per release asset: state, publication date, tag, asset name. Any API error stops the script.
list_assets() {
    gh api --paginate "repos/${REPO}/releases?per_page=100" --jq \
        '.[] | (if .draft then "draft" elif .prerelease then "prerelease" else "published" end) as $state
         | . as $release | .assets[] | [$state, ($release.published_at // "-"), $release.tag_name, .name] | @tsv' \
        > "${WORK}/assets" || die "cannot list the releases of ${REPO}"
}

has_asset() { # tag, asset name
    awk -F'\t' -v tag="$1" -v name="$2" '$3 == tag && $4 == name { found = 1 } END { exit !found }' "${WORK}/assets"
}

# Sets TAG to the newest published Sparkle release, recognized by its update zip; empty before the first one.
# Its feed is the one to keep: a DMG-only release may carry an outdated copy. A lost feed is an error, not "no feed".
find_source() {
    TAG="$(awk -F'\t' '$1 == "published" && $4 == "SideClick-" substr($3, 2) ".zip" { print $2 "\t" $3 }' "${WORK}/assets" | LC_ALL=C sort | tail -n 1 | cut -f2)"
    if [[ -n "${TAG}" ]]; then
        has_asset "${TAG}" appcast.xml || die "${TAG} has lost its appcast.xml. Restore it first. ${HELP}"
    elif awk -F'\t' '$1 == "published" && $4 == "appcast.xml" { found = 1 } END { exit !found }' "${WORK}/assets"; then
        die "a published appcast.xml exists, but the update zip it offers is gone. Restore the zip first. ${HELP}"
    fi
}

download() { # tag, asset name; saved as ${WORK}/<tag>/<asset name>
    mkdir -p "${WORK}/$1"
    gh release download "$1" --repo "${REPO}" --pattern "$2" --dir "${WORK}/$1" >/dev/null || die "cannot download $2 from $1"
    [[ -s "${WORK}/$1/$2" ]] || die "$2 from $1 is empty"
}

keep() {
    local out="$1" version zip
    rm -f "${out}/appcast.xml"
    list_assets
    find_source
    if [[ -z "${TAG}" ]]; then
        echo "No release offers in-app updates yet; there is no feed to keep."
        return
    fi
    version="${TAG#v}"
    zip="SideClick-${version}.zip"
    download "${TAG}" appcast.xml
    download "${TAG}" "${zip}"

    # The feed must still offer exactly this release and verify with the public key of its app.
    ditto -x -k "${WORK}/${TAG}/${zip}" "${WORK}/app"
    swift "${ROOT_DIR}/Scripts/verify_update_signatures.swift" "${WORK}/app/SideClick.app" "${WORK}/${TAG}/${zip}" "${WORK}/${TAG}/appcast.xml" \
        "https://github.com/${REPO}/releases/download/${TAG}/${zip}"

    mkdir -p "${out}"
    cp "${WORK}/${TAG}/appcast.xml" "${out}/appcast.xml"
    echo "Keeping the feed from ${TAG}. In-app updates stay at version ${version}."
    if [[ "${GITHUB_ACTIONS:-}" == "true" ]]; then
        echo "::warning title=In-app updates stay at ${version}::People using in-app updates are not offered this DMG-only release. They need a release with Sparkle."
    fi
}

guard() {
    local version="$1" dir="$2"
    list_assets
    # Replacing only the DMG of a Sparkle release, draft or published, would leave files of two different builds in it.
    if has_asset "v${version}" "SideClick-${version}.zip"; then
        die "v${version} is already a release with in-app updates; choose a new version"
    fi
    find_source
    if [[ -z "${TAG}" ]]; then
        [[ ! -e "${dir}/appcast.xml" ]] || die "unexpected appcast.xml; no published release has one"
        echo "PASS: no feed to keep"
        return
    fi
    [[ -s "${dir}/appcast.xml" ]] || die "appcast.xml is missing; publishing would break in-app updates for existing users"
    download "${TAG}" appcast.xml
    cmp -s "${WORK}/${TAG}/appcast.xml" "${dir}/appcast.xml" || die "appcast.xml is not the newest feed (${TAG}); run the workflow again"
    echo "PASS: the feed from ${TAG} is kept"
}

check() {
    local latest
    list_assets
    find_source
    if [[ -z "${TAG}" ]]; then
        echo "PASS: no release offers in-app updates yet"
        return
    fi
    latest="$(gh api "repos/${REPO}/releases/latest" --jq .tag_name)" || die "cannot read the latest release"
    if [[ "${latest}" != "${TAG}" ]]; then
        has_asset "${latest}" appcast.xml || die "${latest} has no appcast.xml, so in-app updates are broken for existing users. ${HELP}"
        download "${TAG}" appcast.xml
        download "${latest}" appcast.xml
        cmp -s "${WORK}/${TAG}/appcast.xml" "${WORK}/${latest}/appcast.xml" ||
            die "${latest} does not carry the feed of ${TAG}, so existing users are not offered ${TAG}. ${HELP}"
    fi
    echo "PASS: ${latest} has the update feed of ${TAG}"
}

case "${1:-}" in
    keep) [[ $# == 2 ]] || usage; keep "$2" ;;
    guard) [[ $# == 3 && "$2" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || usage; guard "$2" "$3" ;;
    check) [[ $# == 1 ]] || usage; check ;;
    *) usage ;;
esac
