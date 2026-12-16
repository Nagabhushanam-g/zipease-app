import struct
import tempfile
import unittest
import zipfile
from pathlib import Path

from verify_16k_elf import load_alignments, verify_bundle


def make_elf(align: int) -> bytes:
    raw = bytearray(128)
    raw[:4] = b"\x7fELF"
    raw[4:6] = b"\x02\x01"  # 64-bit, little-endian
    struct.pack_into("<Q", raw, 32, 64)  # e_phoff
    struct.pack_into("<H", raw, 54, 56)  # e_phentsize
    struct.pack_into("<H", raw, 56, 1)   # e_phnum
    struct.pack_into("<I", raw, 64, 1)   # PT_LOAD
    struct.pack_into("<Q", raw, 64 + 48, align)
    return bytes(raw)


class AlignmentTests(unittest.TestCase):
    def test_aligned_elf(self):
        self.assertEqual(load_alignments(make_elf(16384)), [16384])
        self.assertEqual(load_alignments(make_elf(65536)), [65536])

    def test_invalid_elf_rejected(self):
        with self.assertRaises(ValueError):
            load_alignments(b"not an ELF file")
        with self.assertRaises(ValueError):
            load_alignments(make_elf(16384)[:80])

    def test_bundle_all_libraries_must_be_aligned(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "release.aab"
            with zipfile.ZipFile(path, "w") as z:
                z.writestr("base/lib/arm64-v8a/libflutter.so", make_elf(16384))
                z.writestr("base/lib/x86_64/libapp.so", make_elf(65536))
            self.assertEqual(verify_bundle(path), 2)
            with zipfile.ZipFile(path, "w") as z:
                z.writestr("base/lib/arm64-v8a/libflutter.so", make_elf(4096))
            with self.assertRaisesRegex(ValueError, "below 16 KiB"):
                verify_bundle(path)

    def test_missing_64bit_libraries_is_failure(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "release.aab"
            with zipfile.ZipFile(path, "w") as z:
                z.writestr("base/manifest/AndroidManifest.xml", b"manifest")
            with self.assertRaisesRegex(ValueError, "No 64-bit"):
                verify_bundle(path)


if __name__ == "__main__":
    unittest.main()
