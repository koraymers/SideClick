#!/usr/bin/env bash
# End-to-end test of the pinned Sparkle build with a throwaway app, keys and bundle identifier:
# a real hardened in-place update, three tampering rejections and a library-injection check.
# Needs a logged-in graphical session. Uses no production credentials, Keychain items or SideClick settings.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_ID="test.sideclick.sparkle-smoke"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/sideclick-smoke.XXXXXX")"
WORK="$(cd "${WORK}" && pwd -P)"
PORT="$((20000 + RANDOM % 20000))"
LOG="${WORK}/log.txt"
ARTIFACTS="${WORK}/artifacts"
APP="${WORK}/installed/Smoke.app"
SERVER_PID=""
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

stop_app() { pkill -f "${WORK}/installed/" 2>/dev/null || true; }
cleanup() {
    [[ -z "${SERVER_PID}" ]] || kill "${SERVER_PID}" 2>/dev/null || true
    stop_app
    "${LSREGISTER}" -u "${APP}" >/dev/null 2>&1 || true
    defaults delete "${TEST_ID}" >/dev/null 2>&1 || true
    rm -rf "${HOME}/Library/Caches/${TEST_ID}" "${HOME}/Library/HTTPStorages/${TEST_ID}" \
        "${HOME}/Library/Preferences/${TEST_ID}.plist" "${WORK}"
}
trap cleanup EXIT
die() { echo "FAIL: $*" >&2; [[ ! -s "${LOG}" ]] || sed 's/^/    /' "${LOG}" >&2; exit 1; }

"${ROOT_DIR}/Scripts/prepare_sparkle.sh" --bundle-id "${TEST_ID}" --output "${ARTIFACTS}"
if ! xcodebuild -version >/dev/null 2>&1; then
    DEVELOPER_DIR="$(ls -d /Applications/Xcode*.app | grep -v '/Xcodes\.app$' | sort -V | tail -n 1)/Contents/Developer"
    export DEVELOPER_DIR
fi

echo "==> Building test app"
swiftc -O -swift-version 6 -target arm64-apple-macos13.0 -F "${ARTIFACTS}/SparkleStatic.xcframework/macos-arm64" \
    "${ROOT_DIR}/Tests/SparkleSmoke/main.swift" -o "${WORK}/Smoke"
cat > "${WORK}/keys.swift" <<'SWIFT'
import CryptoKit
import Foundation
for name in ["good", "other"] {
    let key = Curve25519.Signing.PrivateKey()
    try key.rawRepresentation.base64EncodedString().write(toFile: "\(CommandLine.arguments[1])/\(name).key", atomically: true, encoding: .utf8)
    try key.publicKey.rawRepresentation.base64EncodedString().write(toFile: "\(CommandLine.arguments[1])/\(name).pub", atomically: true, encoding: .utf8)
}
SWIFT
swift "${WORK}/keys.swift" "${WORK}"

make_app() { # build number
    local app="${WORK}/v$1/Smoke.app" contents="${WORK}/v$1/Smoke.app/Contents"
    mkdir -p "${contents}/MacOS" "${contents}/Resources"
    cp "${WORK}/Smoke" "${contents}/MacOS/Smoke"
    plutil -create xml1 "${contents}/Info.plist"
    local plist="${contents}/Info.plist" pair
    for pair in CFBundleDevelopmentRegion=en CFBundleExecutable=Smoke "CFBundleIdentifier=${TEST_ID}" CFBundleName=Smoke \
        CFBundlePackageType=APPL "CFBundleShortVersionString=0.$1" "CFBundleVersion=$1" LSMinimumSystemVersion=13.0 \
        "SUFeedURL=http://localhost:${PORT}/appcast.xml" "SUPublicEDKey=$(cat "${WORK}/good.pub")" "SmokeLog=${LOG}"; do
        plutil -insert "${pair%%=*}" -string "${pair#*=}" "${plist}"
    done
    for pair in LSUIElement=YES SURequireSignedFeed=YES SUVerifyUpdateBeforeExtraction=YES SURequireFeedBundleIdentifier=YES \
        SUEnableAutomaticChecks=NO SUAllowsAutomaticUpdates=NO SUAllowsPackageUpdates=NO; do
        plutil -insert "${pair%%=*}" -bool "${pair#*=}" "${plist}"
    done
    plutil -insert NSAppTransportSecurity -json '{"NSExceptionDomains":{"localhost":{"NSExceptionAllowsInsecureHTTPLoads":true}}}' "${plist}"
    "${ROOT_DIR}/Scripts/stage_sparkle.sh" "${app}" "${ARTIFACTS}" >/dev/null
    codesign --force --options runtime --identifier "${TEST_ID}.Autoupdate" --sign - "${contents}/MacOS/Autoupdate" 2>/dev/null
    codesign --force --options runtime --sign - "${contents}/MacOS/Updater.app" 2>/dev/null
    codesign --force --options runtime --sign - "${app}" 2>/dev/null
}
make_app 1
make_app 2

# The only expected failure is the local test feed; every other bundle check must pass.
REPORT="$("${ROOT_DIR}/Scripts/verify_sparkle_bundle.sh" "${WORK}/v1/Smoke.app" 2>&1 || true)"
[[ "$(grep -c FAIL <<<"${REPORT}")" == 1 && "${REPORT}" == *"SUFeedURL is not the approved feed"* ]] || die "bundle verification: ${REPORT}"

publish() { # key name
    rm -rf "${WORK}/serve" && mkdir -p "${WORK}/serve"
    # Same archive format and options as Scripts/package_release_archives.sh.
    ditto -c -k --sequesterRsrc --keepParent "${WORK}/v2/Smoke.app" "${WORK}/serve/Smoke.zip"
    local signature length
    signature="$("${ARTIFACTS}/bin/sign_update" -p --ed-key-file "${WORK}/$1.key" "${WORK}/serve/Smoke.zip")"
    length="$(stat -f %z "${WORK}/serve/Smoke.zip")"
    cat > "${WORK}/serve/appcast.xml" <<XML
<?xml version="1.0"?>
<rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" version="2.0"><channel><title>Smoke</title>
<sparkle:bundleIdentifier>${TEST_ID}</sparkle:bundleIdentifier>
<item><title>0.2</title><sparkle:version>2</sparkle:version><sparkle:shortVersionString>0.2</sparkle:shortVersionString>
<enclosure url="http://localhost:${PORT}/Smoke.zip" length="${length}" type="application/octet-stream" sparkle:edSignature="${signature}"/></item></channel></rss>
XML
    "${ARTIFACTS}/bin/sign_update" --ed-key-file "${WORK}/$1.key" "${WORK}/serve/appcast.xml" >/dev/null
}
run_update() { # log line that ends the run; prints nothing, sets INSTALLED
    stop_app
    rm -rf "${WORK}/installed" && mkdir -p "${WORK}/installed"
    cp -R "${WORK}/v1/Smoke.app" "${APP}"
    : > "${LOG}"
    open -n -g "${APP}" --args --update
    local _
    for _ in $(seq 45); do
        if grep -q "$1" "${LOG}"; then break; fi
        sleep 1
    done
    grep -q "$1" "${LOG}" || die "timed out waiting for '$1'"
    sleep 1
    INSTALLED="$(plutil -extract CFBundleVersion raw "${APP}/Contents/Info.plist")"
    codesign --verify --deep --strict "${APP}" || die "installed app has an invalid signature"
}
expect_rejected() { # label, top-level Sparkle error
    run_update "v1: finished"
    [[ "${INSTALLED}" == 1 ]] || die "$1 was installed"
    grep -q "error $2" "${LOG}" && grep -q "error 3002" "${LOG}" || die "$1 failed for another reason than its signature"
    echo "PASS: $1 rejected"
}

mkdir -p "${WORK}/serve"
# Serve by absolute path: publish() replaces the directory between cases.
python3 -I -m http.server "${PORT}" --bind 127.0.0.1 --directory "${WORK}/serve" >/dev/null 2>&1 &
SERVER_PID=$!
disown "${SERVER_PID}"

publish good
run_update "v2: launched"
[[ "${INSTALLED}" == 2 ]] || die "update was not installed"
grep -q "v1: resources true" "${LOG}" || die "Sparkle resources are not reachable"
if grep -q UNEXPECTED "${LOG}"; then die "Sparkle asked for permission on its own"; fi
echo "PASS: hardened in-place update 1 -> 2"

publish good
python3 -I -c 'import sys; p=sys.argv[1]; b=bytearray(open(p,"rb").read()); b[len(b)//2]^=1; open(p,"wb").write(b)' "${WORK}/serve/Smoke.zip"
expect_rejected "altered download" 4005
publish good
sed -i '' 's/<title>0.2/<title>0.3/' "${WORK}/serve/appcast.xml"
expect_rejected "altered feed" 1000
publish other
expect_rejected "wrong signing key" 1000
stop_app

cat > "${WORK}/inject.c" <<'C'
#include <fcntl.h>
#include <stdlib.h>
#include <unistd.h>
__attribute__((constructor)) static void injected(void) { close(open(getenv("SMOKE_MARK"), O_CREAT | O_WRONLY, 0600)); }
C
clang -dynamiclib "${WORK}/inject.c" -o "${WORK}/inject.dylib"
is_injected() { # executable
    rm -f "${WORK}/mark"
    SMOKE_MARK="${WORK}/mark" DYLD_INSERT_LIBRARIES="${WORK}/inject.dylib" "$1" x >/dev/null 2>&1 &
    local pid=$!
    disown "${pid}"
    sleep 1.5
    kill -9 "${pid}" 2>/dev/null || true
    [[ -e "${WORK}/mark" ]]
}
for binary in Smoke Autoupdate Updater.app/Contents/MacOS/Updater; do
    # Control: the same program without hardening must be injectable, or the check proves nothing.
    cp "${WORK}/v1/Smoke.app/Contents/MacOS/${binary}" "${WORK}/control"
    codesign --force --sign - "${WORK}/control" 2>/dev/null
    is_injected "${WORK}/control" || die "injection control did not work for ${binary##*/}"
    if is_injected "${WORK}/v1/Smoke.app/Contents/MacOS/${binary}"; then die "${binary##*/} accepts injected libraries"; fi
done
echo "PASS: all 3 executables refuse injected libraries (unhardened controls accept them)"
