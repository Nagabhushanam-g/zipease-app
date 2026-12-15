import unittest

from verify_admob_ids import validate_ids

APP = "ca-app-pub-1234567890123456~1234567890"
BANNER = "ca-app-pub-1234567890123456/1234567890"
INTERSTITIAL = "ca-app-pub-1234567890123456/0987654321"


class AdMobReleaseValidationTests(unittest.TestCase):
    def test_valid_ids_have_one_publisher_and_distinct_units(self):
        validate_ids(APP, BANNER, INTERSTITIAL)

    def test_rejects_wrong_publisher(self):
        with self.assertRaises(ValueError):
            validate_ids(APP, "ca-app-pub-2222222222222222/1234567890", INTERSTITIAL)

    def test_rejects_test_ids(self):
        with self.assertRaises(ValueError):
            validate_ids("ca-app-pub-3940256099942544~3347511713",
                         BANNER, INTERSTITIAL)

    def test_rejects_same_units(self):
        with self.assertRaises(ValueError):
            validate_ids(APP, BANNER, BANNER)

    def test_rejects_missing_or_malformed_id(self):
        with self.assertRaises(ValueError):
            validate_ids(APP, "", INTERSTITIAL)
        with self.assertRaises(ValueError):
            validate_ids("not-an-id", BANNER, INTERSTITIAL)


if __name__ == "__main__":
    unittest.main()
