#!/usr/bin/env bash
# Fails unless a signed app contains a complete, hardened, statically linked Sparkle and safe updater settings.
# Signature checks alone are not enough: run Scripts/test_sparkle_update.sh as well.
set -euo pipefail

[[ $# -ge 1 && -d "$1/Contents/MacOS" ]] || { echo "Usage: Scripts/verify_sparkle_bundle.sh <App.app> [--allow-unconfigured]" >&2; exit 2; }
APP="$1"
ALLOW_UNCONFIGURED="${2:-}"
PLIST="${APP}/Contents/Info.plist"
FAILED=0
fail() { echo "FAIL: $*" >&2; FAILED=1; }
plist() { plutil -extract "$1" raw "${2:-${PLIST}}" 2>/dev/null || true; }

APP_ID="$(plist CFBundleIdentifier)"
MAIN="${APP}/Contents/MacOS/$(plist CFBundleExecutable)"

codesign --verify --deep --strict "${APP}" || fail "code signature is invalid"

BINARIES=0
while IFS= read -r -d '' file; do
    file -b "${file}" | grep -q "^Mach-O" || continue
    BINARIES=$((BINARIES + 1))
    name="${file#"${APP}/"}"
    details="$(codesign -d --verbose=2 "${file}" 2>&1 || true)"
    grep -Eq 'flags=0x[0-9a-f]+\([^)]*runtime' <<<"${details}" || fail "${name}: Hardened Runtime is off"
    [[ -z "$(codesign -d --entitlements - --xml "${file}" 2>/dev/null)" ]] || fail "${name}: has entitlements; SideClick ships none"
    if otool -L "${file}" | grep -q "Sparkle.framework"; then fail "${name}: loads Sparkle dynamically"; fi
done < <(find "${APP}" -type f -print0)
[[ ${BINARIES} -ge 3 ]] || fail "expected at least 3 executables, found ${BINARIES}"

# Guards against a build made without SIDECLICK_SPARKLE=1, which has no updater at all.
SYMBOLS="$(strings -a "${MAIN}")"
grep -q "SPUUpdater" <<<"${SYMBOLS}" || fail "Sparkle is not linked into the app; build with SIDECLICK_SPARKLE=1"

[[ -x "${APP}/Contents/MacOS/Autoupdate" ]] || fail "Autoupdate is missing or not executable"
[[ -x "${APP}/Contents/MacOS/Updater.app/Contents/MacOS/Updater" ]] || fail "Updater.app is missing or incomplete"
[[ "$(plist CFBundleIdentifier "${APP}/Contents/MacOS/Updater.app/Contents/Info.plist")" == "${APP_ID}.Updater" ]] || fail "Updater.app has the wrong bundle identifier"
for resource in SUUpdateAlert.nib SUUpdatePermissionPrompt.nib ReleaseNotesColorStyle.css Licenses/Sparkle.txt {en,tr,es,zh-Hans,de,fr,it,ru}.lproj/Sparkle.strings; do
    [[ -e "${APP}/Contents/Resources/${resource}" ]] || fail "missing resource ${resource}"
done

if [[ -z "$(plist SUFeedURL)" && -z "$(plist SUPublicEDKey)" && "${ALLOW_UNCONFIGURED}" == "--allow-unconfigured" ]]; then
    echo "NOTE: no update feed or public key is configured; in-app updates must stay unavailable."
else
    [[ "$(plist SUFeedURL)" == https://* ]] || fail "SUFeedURL must use https"
    [[ "$(plist SUPublicEDKey | base64 -D 2>/dev/null | wc -c | tr -d ' ')" == 32 ]] || fail "SUPublicEDKey is missing or invalid"
    for key in SURequireSignedFeed SUVerifyUpdateBeforeExtraction SURequireFeedBundleIdentifier; do
        [[ "$(plist "${key}")" == true ]] || fail "${key} must be true"
    done
    for key in SUEnableAutomaticChecks SUAllowsAutomaticUpdates; do
        [[ "$(plist "${key}")" == false ]] || fail "${key} must be false"
    done
fi

[[ ${FAILED} == 0 ]] || exit 1
echo "PASS: ${BINARIES} executables hardened, no entitlements, Sparkle linked statically"
