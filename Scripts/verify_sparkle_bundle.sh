#!/usr/bin/env bash
# Fails unless a signed app contains a complete, hardened, statically linked Sparkle and safe updater settings.
# --allow-unconfigured accepts a missing public key for staging builds; every other check still applies.
# Signature checks alone are not enough: run Scripts/test_sparkle_update.sh as well.
set -euo pipefail

[[ $# -ge 1 && -d "$1/Contents/MacOS" ]] || { echo "Usage: Scripts/verify_sparkle_bundle.sh <App.app> [--allow-unconfigured]" >&2; exit 2; }
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$1"
ALLOW_UNCONFIGURED="${2:-}"
[[ -z "${ALLOW_UNCONFIGURED}" || "${ALLOW_UNCONFIGURED}" == "--allow-unconfigured" ]] || { echo "Unknown option: ${ALLOW_UNCONFIGURED}" >&2; exit 2; }
PLIST="${APP}/Contents/Info.plist"
FAILED=0
fail() { echo "FAIL: $*" >&2; FAILED=1; }
plist() { plutil -extract "$1" raw "${2:-${PLIST}}" 2>/dev/null || true; }

APP_ID="$(plist CFBundleIdentifier)"
MAIN="${APP}/Contents/MacOS/$(plist CFBundleExecutable)"

codesign --verify --deep --strict "${APP}" || fail "code signature is invalid"

# Exactly these programs, so a stray or misplaced executable cannot ship unnoticed.
EXPECTED="$(printf '%s\n' "Contents/MacOS/$(plist CFBundleExecutable)" Contents/MacOS/Autoupdate Contents/MacOS/Updater.app/Contents/MacOS/Updater | LC_ALL=C sort)"
FOUND=""
BINARIES=0
while IFS= read -r -d '' file; do
    file -b "${file}" | grep -q "^Mach-O" || continue
    BINARIES=$((BINARIES + 1))
    name="${file#"${APP}/"}"
    FOUND+="${name}"$'\n'
    details="$(codesign -d --verbose=2 "${file}" 2>&1 || true)"
    grep -Eq 'flags=0x[0-9a-f]+\([^)]*runtime' <<<"${details}" || fail "${name}: Hardened Runtime is off"
    [[ -z "$(codesign -d --entitlements - --xml "${file}" 2>/dev/null)" ]] || fail "${name}: has entitlements; SideClick ships none"
    if otool -L "${file}" | grep -q "Sparkle.framework"; then fail "${name}: loads Sparkle dynamically"; fi
done < <(find "${APP}" -type f -print0)
[[ "$(LC_ALL=C sort <<<"${FOUND%$'\n'}")" == "${EXPECTED}" ]] || fail "unexpected set of executables: $(tr '\n' ' ' <<<"${FOUND}")"
identifier() { codesign -d --verbose=2 "$1" 2>&1 | sed -n 's/^Identifier=//p'; }
[[ "$(identifier "${APP}")" == "${APP_ID}" ]] || fail "the app is signed with the wrong identifier"
[[ "$(identifier "${APP}/Contents/MacOS/Autoupdate")" == "${APP_ID}.Autoupdate" ]] || fail "Autoupdate is signed with the wrong identifier"

# Guards against a build made without SIDECLICK_SPARKLE=1, which has no updater at all.
SYMBOLS="$(strings -a "${MAIN}")"
grep -q "SPUUpdater" <<<"${SYMBOLS}" || fail "Sparkle is not linked into the app; build with SIDECLICK_SPARKLE=1"

[[ -x "${APP}/Contents/MacOS/Autoupdate" ]] || fail "Autoupdate is missing or not executable"
[[ -x "${APP}/Contents/MacOS/Updater.app/Contents/MacOS/Updater" ]] || fail "Updater.app is missing or incomplete"
[[ "$(plist CFBundleIdentifier "${APP}/Contents/MacOS/Updater.app/Contents/Info.plist")" == "${APP_ID}.Updater" ]] || fail "Updater.app has the wrong bundle identifier"
for resource in SUUpdateAlert.nib SUUpdatePermissionPrompt.nib ReleaseNotesColorStyle.css Licenses/Sparkle.txt {en,tr,es,zh-Hans,de,fr,it,ru}.lproj/Sparkle.strings; do
    [[ -e "${APP}/Contents/Resources/${resource}" ]] || fail "missing resource ${resource}"
done

CONFIG_ARGS=()
[[ "${ALLOW_UNCONFIGURED}" != "--allow-unconfigured" ]] || CONFIG_ARGS=(--allow-missing-key)
python3 "${ROOT_DIR}/Scripts/check_update_config.py" "${PLIST}" ${CONFIG_ARGS[@]+"${CONFIG_ARGS[@]}"} || FAILED=1

[[ ${FAILED} == 0 ]] || exit 1
echo "PASS: ${BINARIES} executables hardened, no entitlements, Sparkle linked statically"
