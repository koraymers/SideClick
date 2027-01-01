#!/usr/bin/env python3
"""Validate the updater settings in an app's Info.plist.

The rules mirror UpdateChecker.supportsInAppUpdates(info:); a Swift test runs both against the same cases.
Every rule always applies. --allow-missing-key accepts one difference: no public key yet (staging).
"""
import argparse
import base64
import binascii
import plistlib
import sys

APPROVED_FEED = "https://github.com/koraymers/SideClick/releases/latest/download/appcast.xml"
REQUIRED_FLAGS = {
    "SURequireSignedFeed": True,
    "SUVerifyUpdateBeforeExtraction": True,
    "SURequireFeedBundleIdentifier": True,
    "SUEnableAutomaticChecks": False,
    "SUAllowsAutomaticUpdates": False,
    "SUAllowsPackageUpdates": False,
}


def key_is_valid(key):
    if not isinstance(key, str):
        return False
    try:
        raw = base64.b64decode(key, validate=True)
    except (binascii.Error, ValueError):
        return False
    return len(raw) == 32 and any(raw) and base64.b64encode(raw).decode() == key


def problems(info, allow_missing_key=False):
    found = []
    if info.get("SUFeedURL") != APPROVED_FEED:
        found.append("SUFeedURL is not the approved feed")
    for name, expected in REQUIRED_FLAGS.items():
        # "is" on purpose: 1, 0 and "true" are not property-list booleans.
        if info.get(name) is not expected:
            found.append(f"{name} must be the boolean {str(expected).lower()}")
    key = info.get("SUPublicEDKey", "")
    if not (allow_missing_key and key == "") and not key_is_valid(key):
        found.append("SUPublicEDKey is missing or invalid")
    return found


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("plist")
    parser.add_argument("--allow-missing-key", action="store_true")
    args = parser.parse_args()
    with open(args.plist, "rb") as handle:
        info = plistlib.load(handle)
    found = problems(info, args.allow_missing_key)
    for problem in found:
        print(f"FAIL: {problem}", file=sys.stderr)
    if not found and info.get("SUPublicEDKey", "") == "":
        print("NOTE: no public key is configured; in-app updates stay unavailable in this build.")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
