import hashlib
import tempfile
import unittest
from pathlib import Path

from release_provenance import build_record


class ZipEaseReleaseProvenanceTests(unittest.TestCase):
    def test_valid_bundle_has_reproducible_sha256_and_version(self):
        with tempfile.TemporaryDirectory() as tmp:
            bundle = Path(tmp) / "app-release.aab"
            bundle.write_bytes(b"sample bundle metadata validation")
            commit = "a" * 40
            record = build_record(bundle, commit=commit, run_number=7)
            self.assertEqual(record["package_name"], "com.zipease.zipease")
            self.assertEqual(record["version_code"], 100007)
            self.assertEqual(record["source_commit"], commit)
            self.assertEqual(record["bundle_sha256"],
                             hashlib.sha256(bundle.read_bytes()).hexdigest())
            self.assertEqual(record["bundle_size_bytes"], bundle.stat().st_size)
            self.assertNotIn("password", record)
            self.assertNotIn("admob_app_id", record)

    def test_missing_or_empty_bundle_fails(self):
        with tempfile.TemporaryDirectory() as tmp:
            bundle = Path(tmp) / "app-release.aab"
            with self.assertRaises(ValueError):
                build_record(bundle, commit="b" * 40, run_number=1)
            bundle.touch()
            with self.assertRaises(ValueError):
                build_record(bundle, commit="b" * 40, run_number=1)

    def test_commit_and_run_number_are_validated(self):
        with tempfile.TemporaryDirectory() as tmp:
            bundle = Path(tmp) / "app-release.aab"
            bundle.write_bytes(b"not empty")
            with self.assertRaises(ValueError):
                build_record(bundle, commit="not-a-sha", run_number=1)
            with self.assertRaises(ValueError):
                build_record(bundle, commit="a" * 40, run_number=0)


if __name__ == "__main__":
    unittest.main()
