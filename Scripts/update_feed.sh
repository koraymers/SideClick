#!/usr/bin/env bash
# Keeps in-app updates working when a release is made without them.
#
# Installed copies read appcast.xml from the LATEST release. If that release has none, their update check fails.
# A DMG-only release therefore carries the newest signed feed along unchanged: it still points to the last release
# that was signed for in-app updates. Nothing is re-signed and no private key is needed.
#
#   update_feed.sh keep <dir>             Save the newest published feed as <dir>/appcast.xml after verifying it (macOS).
#   update_feed.sh guard <X.Y.Z> <dir>    Just before publishing a DMG-only release: refuse if it would break the feed.
#   update_feed.sh check                  Fail if the latest published release has lost the feed.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO="${GITHUB_OWNER:-koraymers}/${GITHUB_REPO:-SideClick}"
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

# Tag of the newest published release that has a feed; empty before the first Sparkle release.
feed_tag() {
    awk -F'\t' '$1 == "published" && $4 == "appcast.xml" { print $2 "\t" $3 }' "${WORK}/assets" | LC_ALL=C sort | tail -n 1 | cut -f2
}

download() {
    gh release download "$1" --repo "${REPO}" --pattern "$2" --dir "${WORK}" >/dev/null || die "cannot download $2 from $1"
    [[ -s "${WORK}/$2" ]] || die "$2 from $1 is empty"
}

keep() {
    local out="$1" tag version zip
    rm -f "${out}/appcast.xml"
    list_assets
    tag="$(feed_tag)"
    if [[ -z "${tag}" ]]; then
        echo "No release offers in-app updates yet; there is no feed to keep."
        return
    fi
    download "${tag}" appcast.xml
    version="$(grep -Eo 'releases/download/v[0-9]+\.[0-9]+\.[0-9]+/SideClick-[0-9.]+\.zip' "${WORK}/appcast.xml" | sed -E 's|.*/v([0-9.]+)/.*|\1|' | sort -u || true)"
    [[ "${version}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "the feed in ${tag} does not point to exactly one release"

    # The feed must still verify with the public key of the app it offers.
    zip="SideClick-${version}.zip"
    download "v${version}" "${zip}"
    ditto -x -k "${WORK}/${zip}" "${WORK}/app"
    swift "${ROOT_DIR}/Scripts/verify_update_signatures.swift" "${WORK}/app/SideClick.app" "${WORK}/${zip}" "${WORK}/appcast.xml" \
        "https://github.com/${REPO}/releases/download/v${version}/${zip}"

    mkdir -p "${out}"
    cp "${WORK}/appcast.xml" "${out}/appcast.xml"
    echo "Keeping the feed from ${tag}. In-app updates stay at version ${version}."
    if [[ "${GITHUB_ACTIONS:-}" == "true" ]]; then
        echo "::warning title=In-app updates stay at ${version}::People using in-app updates are not offered this DMG-only release. They need a release with Sparkle."
    fi
}

guard() {
    local version="$1" dir="$2" tag
    list_assets
    # Replacing only the DMG of a Sparkle release, draft or published, would leave files of two different builds in it.
    if awk -F'\t' -v tag="v${version}" -v zip="SideClick-${version}.zip" '$3 == tag && $4 == zip { found = 1 } END { exit !found }' "${WORK}/assets"; then
        die "v${version} is already a release with in-app updates; choose a new version"
    fi
    tag="$(feed_tag)"
    if [[ -z "${tag}" ]]; then
        [[ ! -e "${dir}/appcast.xml" ]] || die "unexpected appcast.xml; no published release has one"
        echo "PASS: no feed to keep"
        return
    fi
    [[ -s "${dir}/appcast.xml" ]] || die "appcast.xml is missing; publishing would break in-app updates for existing users"
    download "${tag}" appcast.xml
    cmp -s "${WORK}/appcast.xml" "${dir}/appcast.xml" || die "appcast.xml is not the newest feed (${tag}); run the workflow again"
    echo "PASS: the feed from ${tag} is kept"
}

check() {
    local latest tag
    list_assets
    tag="$(feed_tag)"
    if [[ -z "${tag}" ]]; then
        echo "PASS: no release offers in-app updates yet"
        return
    fi
    latest="$(gh api "repos/${REPO}/releases/latest" --jq .tag_name)" || die "cannot read the latest release"
    if ! awk -F'\t' -v tag="${latest}" '$3 == tag && $4 == "appcast.xml" { found = 1 } END { exit !found }' "${WORK}/assets"; then
        die "${latest} has no appcast.xml, so in-app updates are broken for existing users. See \"Keeping the update feed\" in docs/RELEASE.md."
    fi
    echo "PASS: ${latest} has an update feed"
}

case "${1:-}" in
    keep) [[ $# == 2 ]] || usage; keep "$2" ;;
    guard) [[ $# == 3 && "$2" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || usage; guard "$2" "$3" ;;
    check) [[ $# == 1 ]] || usage; check ;;
    *) usage ;;
esac
