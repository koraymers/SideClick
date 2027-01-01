#!/usr/bin/env bash
# Builds the pinned Sparkle source into a static XCFramework plus its installer tools and resources.
# Why static, and how the output is used: docs/SPARKLE_DEPENDENCY.md
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEP_DIR="${ROOT_DIR}/Dependencies/Sparkle"
# shellcheck source=../Dependencies/Sparkle/sparkle.lock
source "${DEP_DIR}/sparkle.lock"

BUNDLE_ID="${SPARKLE_HOST_BUNDLE_ID}"
OUT_DIR="${DEP_DIR}/artifacts"
MODE="build"

usage() {
    cat <<'USAGE'
Usage: Scripts/prepare_sparkle.sh [--check | --force] [--bundle-id ID --output DIR]
  (none)       Build Sparkle, or do nothing if the prepared output is intact and current.
  --check      Only verify the prepared output; never downloads or builds.
  --force      Rebuild even if the output is current.
  --bundle-id  Host bundle identifier compiled into Sparkle (tests only; needs --output).
  --output     Output directory (default: Dependencies/Sparkle/artifacts).
USAGE
}
die() { echo "ERROR: $*" >&2; exit 1; }

CUSTOM_ID=0 CUSTOM_OUT=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --check) MODE="check" ;;
        --force) MODE="force" ;;
        --bundle-id) BUNDLE_ID="${2:?--bundle-id needs a value}"; CUSTOM_ID=1; shift ;;
        --output) OUT_DIR="${2:?--output needs a value}"; CUSTOM_OUT=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
    shift
done
[[ "${BUNDLE_ID}" =~ ^[A-Za-z0-9.-]+$ ]] || die "invalid bundle identifier: ${BUNDLE_ID}"
[[ ${CUSTOM_ID} == 0 || ${CUSTOM_OUT} == 1 ]] || die "--bundle-id needs --output, so a test build can never replace the production output"

# Identifies the inputs: pinned source, this recipe and the host bundle identifier.
RECIPE="$( { cat "${DEP_DIR}/sparkle.lock" "${BASH_SOURCE[0]}"; echo "${BUNDLE_ID}"; } | shasum -a 256 | cut -d' ' -f1)"

manifest() { # dir
    (cd "$1" && find . -type f ! -name MANIFEST.sha256 -print0 | LC_ALL=C sort -z | xargs -0 shasum -a 256)
}
# What the manifest cannot see: which files are executable, and where the framework's symbolic links point.
layout() { # dir
    (cd "$1" && { find . -type f -perm -u+x -exec printf 'executable %s\n' {} +
        find . -type l -exec stat -f 'link %N -> %Y' {} +; } | LC_ALL=C sort)
}
is_current() {
    [[ -f "${OUT_DIR}/MANIFEST.sha256" && -f "${OUT_DIR}/BUILD-INFO" ]] || { echo "not prepared"; return 1; }
    grep -qx "RECIPE=${RECIPE}" "${OUT_DIR}/BUILD-INFO" || { echo "out of date (lock file or recipe changed)"; return 1; }
    diff <(manifest "${OUT_DIR}") "${OUT_DIR}/MANIFEST.sha256" >/dev/null || { echo "modified after it was built"; return 1; }
    diff <(layout "${OUT_DIR}") "${OUT_DIR}/LAYOUT" >/dev/null || { echo "damaged (executable permissions or links changed)"; return 1; }
}

if REASON="$(is_current)"; then
    [[ "${MODE}" == "force" ]] || { echo "==> Sparkle ${SPARKLE_VERSION} is prepared: ${OUT_DIR}"; exit 0; }
elif [[ "${MODE}" == "check" ]]; then
    die "Sparkle output is ${REASON}. Run Scripts/prepare_sparkle.sh"
fi

# Sparkle's interface files need full Xcode. Use the selected one, else the newest installed, without changing the system setting.
if ! xcodebuild -version >/dev/null 2>&1; then
    XCODE_APP="$(ls -d /Applications/Xcode*.app 2>/dev/null | grep -v '/Xcodes\.app$' | sort -V | tail -n 1 || true)"
    [[ -n "${XCODE_APP}" ]] || die "full Xcode is required to build Sparkle"
    export DEVELOPER_DIR="${XCODE_APP}/Contents/Developer"
    xcodebuild -version >/dev/null || die "cannot use ${XCODE_APP}"
fi
XCODE_VERSION="$(xcodebuild -version | tr '\n' ' ' | sed 's/ $//')"

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/sideclick-sparkle.XXXXXX")"
trap 'rm -rf "${WORK_DIR}"' EXIT
SRC="${WORK_DIR}/src"

# Ignore personal and system git configuration so the checkout is byte-for-byte the pinned source.
sgit() { GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0 git "$@"; }
source_sha256() { (cd "${SRC}" && sgit -c core.quotePath=false ls-files -z | xargs -0 shasum -a 256 | shasum -a 256 | cut -d' ' -f1); }
verify_source() {
    [[ "$(sgit -C "${SRC}" rev-parse HEAD)" == "${SPARKLE_COMMIT}" ]] || die "checked-out commit is not ${SPARKLE_COMMIT}"
    [[ "$(source_sha256)" == "${SPARKLE_SOURCE_SHA256}" ]] || die "Sparkle source does not match SPARKLE_SOURCE_SHA256"
}

echo "==> Fetching Sparkle ${SPARKLE_VERSION} (${SPARKLE_COMMIT})"
sgit init -q --template= "${SRC}"
sgit -C "${SRC}" fetch -q --depth 1 "${SPARKLE_REPOSITORY}" "${SPARKLE_COMMIT}"
sgit -C "${SRC}" -c advice.detachedHead=false checkout -q FETCH_HEAD
verify_source
cmp -s "${SRC}/LICENSE" "${DEP_DIR}/LICENSE" || die "Dependencies/Sparkle/LICENSE differs from the pinned source"

build() { # name, then extra xcodebuild arguments
    local name="$1"; shift
    echo "==> Building ${name} (${XCODE_VERSION})"
    if ! (cd "${SRC}" && xcodebuild -project Sparkle.xcodeproj -configuration Release \
        -onlyUsePackageVersionsFromResolvedFile -clonedSourcePackagesDirPath "${WORK_DIR}/packages" \
        ARCHS=arm64 ONLY_ACTIVE_ARCH=NO \
        "SPARKLE_BUNDLE_IDENTIFIER=${BUNDLE_ID}" \
        SPARKLE_EMBED_INSTALLER_LAUNCHER_XPC_SERVICE=0 SPARKLE_EMBED_DOWNLOADER_XPC_SERVICE=0 \
        ENABLE_MODULE_VERIFIER=NO GCC_GENERATE_DEBUGGING_SYMBOLS=NO \
        "SYMROOT=${WORK_DIR}/${name}" "OBJROOT=${WORK_DIR}/${name}-obj" "MODULE_CACHE_DIR=${WORK_DIR}/modules" \
        "$@") >"${WORK_DIR}/${name}.log" 2>&1; then
        grep -E "error:|BUILD FAILED" "${WORK_DIR}/${name}.log" >&2 || tail -n 30 "${WORK_DIR}/${name}.log" >&2
        die "Sparkle build failed (${name})"
    fi
}
# Two passes: a command-line MACH_O_TYPE applies to every target and would turn the installer tools into
# static archives. Tools and resources come from the normal pass, only the library from the static pass.
build tools -target Sparkle -target sign_update -target generate_appcast -target generate_keys
build static -target Sparkle MACH_O_TYPE=staticlib
verify_source

STAGE="${WORK_DIR}/artifacts"
mkdir -p "${STAGE}/Tools" "${STAGE}/Resources" "${STAGE}/bin"

FRAMEWORK="${WORK_DIR}/static/Release/Sparkle.framework"
file "${FRAMEWORK}/Versions/B/Sparkle" | grep -q "ar archive" || die "Sparkle library is not static"
rm -rf "${FRAMEWORK}/Autoupdate" "${FRAMEWORK}/Updater.app" "${FRAMEWORK}"/Versions/B/{Autoupdate,Updater.app,_CodeSignature}
find "${FRAMEWORK}/Versions/B/Resources" -mindepth 1 -maxdepth 1 ! -name Info.plist -exec rm -rf {} +
xcodebuild -create-xcframework -framework "${FRAMEWORK}" -output "${STAGE}/SparkleStatic.xcframework" >/dev/null

BUILT="${WORK_DIR}/tools/Release"
cp "${BUILT}/Autoupdate" "${STAGE}/Tools/"
cp -R "${BUILT}/Updater.app" "${STAGE}/Tools/"
cp "${BUILT}/sign_update" "${BUILT}/generate_appcast" "${BUILT}/generate_keys" "${STAGE}/bin/"
chmod 755 "${STAGE}/Tools/Autoupdate" "${STAGE}/Tools/Updater.app/Contents/MacOS/Updater" "${STAGE}"/bin/*

# Only SideClick's eight languages: extra .lproj folders would make macOS treat the app as localized in them.
RES="${BUILT}/Sparkle.framework/Versions/B/Resources"
cp -R "${RES}"/*.nib "${RES}/ReleaseNotesColorStyle.css" "${STAGE}/Resources/"
for pair in Base:en de:de es:es fr:fr it:it ru:ru tr:tr zh_CN:zh-Hans; do
    [[ -f "${RES}/${pair%%:*}.lproj/Sparkle.strings" ]] || die "missing Sparkle localization ${pair%%:*}"
    mkdir -p "${STAGE}/Resources/${pair##*:}.lproj"
    cp "${RES}/${pair%%:*}.lproj/Sparkle.strings" "${STAGE}/Resources/${pair##*:}.lproj/"
done
cp "${SRC}/LICENSE" "${STAGE}/LICENSE"

# Hardened Runtime and no entitlements from the start. Release packaging signs these again.
for tool in "Autoupdate" "Updater.app"; do
    codesign --force --options runtime --identifier "${BUNDLE_ID}.${tool%.app}" --sign - "${STAGE}/Tools/${tool}" 2>/dev/null
    codesign --verify --strict "${STAGE}/Tools/${tool}"
done
for binary in "${STAGE}/Tools/Autoupdate" "${STAGE}/Tools/Updater.app/Contents/MacOS/Updater"; do
    file "${binary}" | grep -q "Mach-O 64-bit executable arm64" || die "${binary##*/} is not an arm64 executable"
done
[[ "$(plutil -extract CFBundleIdentifier raw "${STAGE}/Tools/Updater.app/Contents/Info.plist")" == "${BUNDLE_ID}.Updater" ]] || die "Updater.app has the wrong bundle identifier"

cat > "${STAGE}/BUILD-INFO" <<INFO
SPARKLE_VERSION=${SPARKLE_VERSION}
SPARKLE_COMMIT=${SPARKLE_COMMIT}
HOST_BUNDLE_ID=${BUNDLE_ID}
RECIPE=${RECIPE}
XCODE=${XCODE_VERSION}
INFO
layout "${STAGE}" > "${WORK_DIR}/LAYOUT"
mv "${WORK_DIR}/LAYOUT" "${STAGE}/LAYOUT"
manifest "${STAGE}" > "${WORK_DIR}/MANIFEST.sha256"
mv "${WORK_DIR}/MANIFEST.sha256" "${STAGE}/MANIFEST.sha256"

if [[ -e "${OUT_DIR}" && ! -f "${OUT_DIR}/BUILD-INFO" ]]; then
    die "refusing to replace ${OUT_DIR}: not created by this script"
fi
mkdir -p "$(dirname "${OUT_DIR}")"
rm -rf "${OUT_DIR}"
mv "${STAGE}" "${OUT_DIR}"
echo "==> Ready: ${OUT_DIR}"
