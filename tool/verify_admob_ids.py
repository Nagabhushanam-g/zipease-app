#!/usr/bin/env python3
"""Validate live AdMob configuration before generating a production ZipEase AAB."""
import os
import re

TEST_PUBLISHER = "3940256099942544"
APP_PATTERN = re.compile(r"ca-app-pub-([0-9]{16})~([0-9]{10})")
UNIT_PATTERN = re.compile(r"ca-app-pub-([0-9]{16})/([0-9]{10})")


def validate_ids(app_id: str, banner_id: str, interstitial_id: str) -> None:
    values = {
        "ZIPEASE_ADMOB_APP_ID": (app_id, APP_PATTERN),
        "ZIPEASE_ADMOB_BANNER_ID": (banner_id, UNIT_PATTERN),
        "ZIPEASE_ADMOB_INTERSTITIAL_ID": (interstitial_id, UNIT_PATTERN),
    }
    publishers = {}
    for label, (value, pattern) in values.items():
        match = pattern.fullmatch(value.strip())
        if not match:
            raise ValueError(f"{label} must be a valid live AdMob identifier.")
        if match.group(1) == TEST_PUBLISHER:
            raise ValueError(f"{label} must not use Google's public test publisher.")
        publishers[label] = match.group(1)
    if len(set(publishers.values())) != 1:
        raise ValueError("The AdMob app, banner and interstitial IDs must all belong to one publisher.")
    if banner_id.strip() == interstitial_id.strip():
        raise ValueError("Use separate Banner and Interstitial ad units.")


if __name__ == "__main__":
    try:
        validate_ids(
            os.environ.get("ZIPEASE_ADMOB_APP_ID", ""),
            os.environ.get("ZIPEASE_ADMOB_BANNER_ID", ""),
            os.environ.get("ZIPEASE_ADMOB_INTERSTITIAL_ID", ""),
        )
    except ValueError as error:
        raise SystemExit(f"::error::{error}") from error
    print("Validated non-test ZipEase AdMob app and distinct ad units for one publisher.")
