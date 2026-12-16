#!/usr/bin/env python3
"""Verify 64-bit ELF LOAD segments in a Play AAB support 16 KiB pages.

This checks ELF segment alignment, not APK ZIP alignment. A separate bundletool
check is needed for AAB package alignment when native libraries are uncompressed.
"""
from __future__ import annotations

import argparse
import struct
import zipfile
from pathlib import Path

MIN_ALIGNMENT = 16 * 1024
ABI_64 = ("/arm64-v8a/", "/x86_64/")


def load_alignments(blob: bytes) -> list[int]:
    if len(blob) < 64 or blob[:4] != b"\x7fELF":
        raise ValueError("Not an ELF file")
    elf_class, data_encoding = blob[4], blob[5]
    if elf_class not in (1, 2) or data_encoding not in (1, 2):
        raise ValueError("Unsupported ELF class or byte order")
    endian = "<" if data_encoding == 1 else ">"
    if elf_class == 2:
        ph_offset = struct.unpack_from(endian + "Q", blob, 32)[0]
        ph_entry_size, ph_count = struct.unpack_from(endian + "HH", blob, 54)
        min_entry_size, align_offset = 56, 48
    else:
        ph_offset = struct.unpack_from(endian + "I", blob, 28)[0]
        ph_entry_size, ph_count = struct.unpack_from(endian + "HH", blob, 42)
        min_entry_size, align_offset = 32, 28
    if ph_entry_size < min_entry_size or ph_count == 0 or ph_count > 2000:
        raise ValueError("Invalid ELF program headers")
    if ph_offset + ph_entry_size * ph_count > len(blob):
        raise ValueError("Truncated ELF program headers")
    alignments: list[int] = []
    for index in range(ph_count):
        offset = ph_offset + ph_entry_size * index
        p_type = struct.unpack_from(endian + "I", blob, offset)[0]
        if p_type == 1:  # PT_LOAD
            alignment_type = "Q" if elf_class == 2 else "I"
            alignments.append(struct.unpack_from(endian + alignment_type,
                                                 blob, offset + align_offset)[0])
    if not alignments:
        raise ValueError("No PT_LOAD segments in ELF library")
    return alignments


def verify_bundle(bundle: Path) -> int:
    if not bundle.is_file():
        raise ValueError("AAB file not found")
    checked = 0
    with zipfile.ZipFile(bundle) as archive:
        for name in archive.namelist():
            if not name.endswith(".so") or not any(abi in name for abi in ABI_64):
                continue
            aligns = load_alignments(archive.read(name))
            bad = [value for value in aligns if value < MIN_ALIGNMENT]
            if bad:
                raise ValueError(f"{name}: ELF LOAD alignment below 16 KiB: {bad}")
            print(f"OK: {name} (minimum LOAD alignment {min(aligns)} bytes)")
            checked += 1
    if checked == 0:
        raise ValueError("No 64-bit native libraries found in Flutter Play AAB")
    return checked


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bundle", type=Path, required=True)
    arguments = parser.parse_args()
    try:
        count = verify_bundle(arguments.bundle)
    except (ValueError, zipfile.BadZipFile, OSError) as exc:
        parser.exit(1, f"::error::16 KiB ELF alignment verification failed: {exc}\n")
    print(f"Verified {count} native 64-bit libraries for 16 KiB ELF LOAD alignment.")


if __name__ == "__main__":
    main()
