import tempfile
import unittest
from pathlib import Path

from prepare_website import SAMPLE_ID, build_site


class ZipEaseHostingTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="zipease_site_test_")
        self.addCleanup(self.temp.cleanup)
        self.output = Path(self.temp.name) / "public"

    def test_privacy_and_home_are_generated_with_contact(self):
        build_site("Example Developer", "help@example.com", None, self.output)
        self.assertTrue((self.output / "icon.png").is_file())
        self.assertTrue((self.output / "styles.css").is_file())
        self.assertFalse((self.output / "app-ads.txt").exists())
        policy = (self.output / "privacy.html").read_text(encoding="utf-8")
        self.assertIn("Example Developer", policy)
        self.assertIn("mailto:help@example.com", policy)
        self.assertIn("Google Mobile Ads SDK", policy)
        self.assertIn("ZipEase-controlled server", policy)
        self.assertIn("privacy.html", (self.output / "index.html").read_text())

    def test_valid_publisher_id_generates_correct_app_ads_txt(self):
        build_site("Example", "help@example.com", "pub-1234567890123456",
                   self.output)
        self.assertEqual(
            (self.output / "app-ads.txt").read_text(encoding="utf-8"),
            "google.com, pub-1234567890123456, DIRECT, "
            "f08c47fec0942fa0\n",
        )

    def test_invalid_and_sample_publisher_ids_are_rejected(self):
        for value in ["ca-app-pub-1234567890123456~1234567890",
                      SAMPLE_ID, "pub-INVALID", "pub-123"]:
            with self.subTest(value=value):
                with self.assertRaises(ValueError):
                    build_site("Example", "help@example.com", value,
                               self.output)

    def test_no_contact_or_bad_email_is_rejected(self):
        for name, email in [("", "help@example.com"),
                            ("Example", ""),
                            ("Example", "not-an-email")]:
            with self.subTest(name=name, email=email):
                with self.assertRaises(ValueError):
                    build_site(name, email, None, self.output)

    def test_regenerating_without_id_removes_previous_ads_file(self):
        build_site("Example", "help@example.com",
                   "pub-1234567890123456", self.output)
        self.assertTrue((self.output / "app-ads.txt").exists())
        build_site("Example", "help@example.com", None, self.output)
        self.assertFalse((self.output / "app-ads.txt").exists())

    def test_publisher_name_is_escaped_for_html(self):
        build_site('Example <Publisher> & Sons', "help@example.com",
                   None, self.output)
        html = (self.output / "privacy.html").read_text(encoding="utf-8")
        self.assertIn("Example &lt;Publisher&gt; &amp; Sons", html)
        self.assertNotIn("Example <Publisher>", html)


if __name__ == "__main__":
    unittest.main()
