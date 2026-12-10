#!/usr/bin/env python3
"""Verify Play variant configuration, merged permissions and AAB structure.

This check deliberately examines both the checked-in generator's output and
the manifest produced by Android's merger, including plugin permissions.
"""
from __future__ import annotations

import os
import re
import sys
import zipfile
from pathlib import Path
from xml.etree import ElementTree as ET

ANDROID_NS = "{http://schemas.android.com/apk/res/android}"
BLOCKED = {
    "android.permission.REQUEST_INSTALL_PACKAGES",
    "android.permission.MANAGE_EXTERNAL_STORAGE",
    "android.permission.READ_EXTERNAL_STORAGE",
    "android.permission.WRITE_EXTERNAL_STORAGE",
}
TEST_APP_ID = "ca-app-pub-3940256099942544~3347511713"
MANIFEST = Path("android/app/src/main/AndroidManifest.xml")
GRADLE = Path("android/app/build.gradle.kts")
BUNDLE = Path("build/app/outputs/bundle/release/app-release.aab")

def validate_manifest(path: Path, *, merged: bool) -> None:
    root = ET.parse(path).getroot()
    permissions = {
        elem.get(ANDROID_NS + "name")
        for elem in root.iter()
        if elem.tag.endswith("uses-permission")
    }
    forbidden = permissions.intersection(BLOCKED)
    if forbidden:
        raise SystemExit(f"{path}: forbidden Play permission(s): {sorted(forbidden)}")
    if not merged:
        app = root.find("application")
        if app is None:
            raise SystemExit("Android manifest has no application element")
        app_id = [
            x.get(ANDROID_NS + "value")
            for x in app.findall("meta-data")
            if x.get(ANDROID_NS + "name")
            == "com.google.android.gms.ads.APPLICATION_ID"
        ]
        if len(app_id) != 1:
            raise SystemExit("Exactly one AdMob application ID is required")
        expected_sample = os.environ.get("ZIPEASE_PLAY_PREFLIGHT") == "true"
        if expected_sample:
            if app_id[0] != TEST_APP_ID:
                raise SystemExit("Preflight must use Google's public TEST app ID")
        elif app_id[0] == TEST_APP_ID or not re.fullmatch(
            r"ca-app-pub-[0-9]{16}~[0-9]{10}", app_id[0] or ""
        ):
            raise SystemExit("Production AAB requires publisher's live AdMob App ID")

def main() -> None:
    for required in (MANIFEST, GRADLE, BUNDLE):
        if not required.is_file():
            raise SystemExit(f"Missing Play build output: {required}")
    gradle = GRADLE.read_text(encoding="utf-8")
    if not re.search(r"targetSdk\s*=\s*36\b", gradle):
        raise SystemExit("Play build must target Android API 36")
    if 'applicationId = "com.zipease.zipease"' not in gradle:
        raise SystemExit("ZipEase application ID unexpectedly changed")
    validate_manifest(MANIFEST, merged=False)

    base = Path("build/app/intermediates")
    merged = [
        path for path in base.rglob("AndroidManifest.xml")
        if ("merged_manifest" in str(path) or "merged_manifests" in str(path))
        and "release" in path.parts
    ] if base.exists() else []
    if not merged:
        raise SystemExit("Cannot locate the Android release merged manifest")
    for path in merged:
        validate_manifest(path, merged=True)

    with zipfile.ZipFile(BUNDLE) as bundle:
        files = set(bundle.namelist())
        if "base/manifest/AndroidManifest.xml" not in files:
            raise SystemExit("Generated AAB is missing its base manifest")
    print(
        "Play preflight passed: API 36, stable package ID, AdMob mode, "
        "no restricted storage/install permissions in merged manifest, valid AAB."
    )

if __name__ == "__main__":
    main()
