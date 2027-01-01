#!/usr/bin/env bash
# Resolve a monotonic CFBundleVersion.
# Source of truth is Resources/BUILD_NUMBER.
# Never use GitHub Actions github.run_number as the build version.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_FILE="${ROOT_DIR}/Resources/BUILD_NUMBER"
MIN_EXCLUSIVE=34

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
    echo "HATA: BUILD_NUMBER ${RESOLVED} kaynak build 34 ve yayinlanan build 29 uzerinde olmali." >&2
    exit 1
fi

if (( RESOLVED < COMMITTED )); then
    echo "HATA: BUILD_NUMBER ${RESOLVED} committed ${COMMITTED} degerinden kucuk olamaz." >&2
    exit 1
fi

printf '%s\n' "${RESOLVED}"
