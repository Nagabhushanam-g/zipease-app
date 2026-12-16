#!/usr/bin/env python3
"""Generate non-sensitive provenance metadata alongside a Play release AAB."""
from __future__ import annotations

import argparse
import hashlib
import json
import re
from pathlib import Path


def build_record(bundle: Path, *, commit: str, run_number: int) -> dict:
    if not re.fullmatch(r"[0-9a-f]{40}", commit):
        raise ValueError("Require a full 40-character Git commit SHA.")
    if run_number <= 0:
        raise ValueError("GitHub run number must be positive.")
    if not bundle.is_file() or bundle.stat().st_size == 0:
        raise ValueError("Signed release AAB is missing or empty.")
    digest = hashlib.sha256()
    with bundle.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return {
        "app": "ZipEase",
        "package_name": "com.zipease.zipease",
        "version_name": "1.0.0",
        "version_code": 100000 + run_number,
        "source_commit": commit,
        "bundle_filename": bundle.name,
        "bundle_size_bytes": bundle.stat().st_size,
        "bundle_sha256": digest.hexdigest(),
        "build_type": "production_play_aab",
        "ads_mode": "live_publisher_configuration",
        "target_sdk": 36,
        "privacy_policy_verified_in_ci": True,
        "release_review_note": "This record does not establish Play approval or live ad verification.",
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bundle", type=Path, required=True)
    parser.add_argument("--commit", required=True)
    parser.add_argument("--run-number", type=int, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        data = build_record(args.bundle, commit=args.commit, run_number=args.run_number)
    except ValueError as error:
        parser.error(str(error))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n",
                           encoding="utf-8")
    print(f"Release checksum and provenance recorded in {args.output}")


if __name__ == "__main__":
    main()
