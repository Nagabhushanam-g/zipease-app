#!/usr/bin/env python3
"""Generate a public ZipEase privacy website without deploying placeholders.

The publisher must supply their approved public name and contact email.
An optional valid AdMob publisher ID adds app-ads.txt. Files are local until
the publisher explicitly deploys them to a dedicated Firebase Hosting site.
"""
import argparse
import datetime
import html
import re
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_OUTPUT = ROOT / "hosting" / "dist"
EMAIL = re.compile(r"^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$")
PUB_ID = re.compile(r"^pub-[0-9]{16}$")
SAMPLE_ID = "pub-3940256099942544"
CERTIFICATION_ID = "f08c47fec0942fa0"

CSS = """
:root{color-scheme:light;font-family:system-ui,-apple-system,'Segoe UI',sans-serif}
*{box-sizing:border-box}body{margin:0;color:#162144;background:#f7f8fd;line-height:1.65}
header{background:#2635a6;color:white;padding:2.2rem 1rem}
.wrap{max-width:790px;margin:auto;padding:0 1.2rem}
h1{font-size:2.2rem;margin:.3rem 0}h2{font-size:1.3rem;margin:1.6rem 0 .5rem}
p,li{font-size:1rem}a{color:#324bd0}header a{color:#fff}
main{background:white;max-width:830px;margin:2rem auto;padding:2rem;
border-radius:18px;box-shadow:0 4px 30px #17265d13}
footer{max-width:830px;margin:0 auto 2rem;padding:0 2rem;color:#475569}
.brand{display:flex;align-items:center;gap:.8rem;font-size:1.1rem;font-weight:700}
.brand img{width:44px;height:44px;border-radius:10px}
.note{background:#eef1ff;padding:1rem;border-radius:12px}
@media(max-width:650px){main{margin:0;border-radius:0;padding:1.25rem}header{padding:1rem}}
"""

def shell(title: str, body: str, publisher: str) -> str:
    return f"""<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="referrer" content="strict-origin-when-cross-origin">
<title>{title} — ZipEase</title>
<link rel="icon" type="image/png" href="icon.png">
<link rel="stylesheet" href="styles.css">
</head><body>
<header><div class="wrap"><div class="brand">
<img src="icon.png" alt="" aria-hidden="true">ZipEase</div>
<h1>{title}</h1></div></header>
<main>{body}</main>
<footer>© {datetime.date.today().year} {publisher}.
<a href="index.html">Home</a> ·
<a href="privacy.html">Privacy policy</a></footer>
</body></html>
"""

def build_site(publisher: str, email: str, publisher_id: str | None,
               output: Path) -> None:
    publisher = publisher.strip()
    email = email.strip()
    if not publisher or len(publisher) > 120:
        raise ValueError("Provide the publisher name shown in your Play listing (1–120 chars).")
    if not EMAIL.fullmatch(email):
        raise ValueError("Provide a valid public support email.")
    # Avoid publishing a template instead of the approved public contact.
    placeholders = ("YOUR_", "YOUR ", "REPLACE_", "REPLACE ", "CHANGE_ME",
                    "TBD", "TODO", "PLACEHOLDER")
    if publisher.upper().startswith(placeholders) or email.upper().startswith(placeholders):
        raise ValueError("Replace template publisher and contact details before publishing.")
    if any(token in email.lower() for token in ("@example.com", "@example.org",
                                                  "@example.net", "@test.com",
                                                  "@invalid")):
        raise ValueError("Use your real public support email, not an example address.")
    if publisher_id is not None:
        publisher_id = publisher_id.strip()
        if not PUB_ID.fullmatch(publisher_id) or publisher_id == SAMPLE_ID:
            raise ValueError("AdMob publisher ID must be your own pub- followed by 16 digits.")

    name = html.escape(publisher, quote=True)
    contact = html.escape(email, quote=True)
    effective = datetime.date.today().strftime("%d %B %Y")
    output.mkdir(parents=True, exist_ok=True)

    home = f"""
<h2>ZIP files made simple</h2>
<p>ZipEase is an Android utility for creating, extracting, organizing,
sharing and backing up ZIP archives on your device.</p>
<p>Files are processed locally. You choose which files to open, save or
share through Android's system file picker.</p>
<p><a href="privacy.html">Read the ZipEase privacy policy</a>.</p>
<p>For support, email <a href="mailto:{contact}">{contact}</a>.</p>
"""
    policy = f"""
<p><strong>Effective date:</strong> {effective}</p>
<p><strong>App:</strong> ZipEase — ZIP &amp; Unzip Files
(<code>com.zipease.zipease</code>)<br>
<strong>Publisher:</strong> {name}<br>
<strong>Contact:</strong> <a href="mailto:{contact}">{contact}</a></p>
<h2>Files you choose to process</h2>
<p>ZipEase creates and extracts ZIP archives locally on your Android device.
The files you select, extracted content, archive names and My Files backups
are not uploaded to a ZipEase-controlled server. Your files stay on-device
unless you choose to export, open in another app, or share them.</p>
<h2>Local storage and backup</h2>
<p>Created ZIPs, extracted files and archive metadata are stored in app-private
storage. You can export files and make a portable My Files backup to a folder
you choose. Restoring a backup adds copies without intentionally overwriting
existing saved archives. Removing the app may delete its private storage;
files already exported elsewhere are not automatically removed.</p>
<h2>Third-party advertising</h2>
<p>ZipEase uses the Google Mobile Ads SDK when advertising is enabled.
Google and its partners may collect or process advertising identifiers,
IP address, device information, approximate location inferred from IP,
advertising interactions and diagnostics to provide and measure ads,
depending on location, device settings and consent. Google's
<a href="https://policies.google.com/privacy">privacy policy</a>
describes its data practices. Where required, ZipEase uses Google's
User Messaging Platform to present privacy choices before requesting ads.
If consent cannot be established, core ZIP features remain available.</p>
<h2>Permissions and sharing</h2>
<p>ZipEase uses Android's system document picker to access files you choose.
Internet access supports advertisements and privacy messaging, not
transmission of your archive contents to a ZipEase server.
Opening or sharing files with other apps subjects those copies to the
destination app's privacy practices.</p>
<h2>Retention and deletion</h2>
<p>ZipEase does not require an account. Local data remains until deleted
through the app or Android storage controls, or until the app is removed.
Exported copies must be deleted separately from their saved destinations.
Google's advertising-data retention is governed by Google's policies.</p>
<h2>Security and changes</h2>
<p>ZipEase uses app-private storage and validates ZIP entries to reduce unsafe
path and archive risks. No system is completely risk-free. We may update
this privacy policy when features or third-party services change.</p>
<h2>Questions</h2>
<p>Contact {name} at <a href="mailto:{contact}">{contact}</a>.</p>
"""
    (output / "index.html").write_text(
        shell("ZIP & Unzip", home, name), encoding="utf-8")
    (output / "privacy.html").write_text(
        shell("Privacy Policy", policy, name), encoding="utf-8")
    (output / "styles.css").write_text(CSS.strip() + "\n", encoding="utf-8")

    icon = ROOT / "platform" / "android" / "zipease_icon.png"
    if not icon.is_file():
        raise FileNotFoundError("The committed ZipEase launcher icon is missing.")
    shutil.copyfile(icon, output / "icon.png")

    ads = output / "app-ads.txt"
    if publisher_id:
        ads.write_text(
            f"google.com, {publisher_id}, DIRECT, {CERTIFICATION_ID}\n",
            encoding="utf-8")
    elif ads.exists():
        # Never accidentally ship a stale publisher ID after a regeneration.
        ads.unlink()

def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--publisher", required=True,
                        help="Approved publisher name from Google Play")
    parser.add_argument("--email", required=True,
                        help="Public support email to display on the website")
    parser.add_argument("--admob-publisher-id",
                        help="Optional publisher ID (pub- plus 16 digits)")
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    args = parser.parse_args()
    try:
        build_site(args.publisher, args.email,
                   args.admob_publisher_id, args.output)
    except (OSError, ValueError) as error:
        parser.error(str(error))
    print(f"Prepared ZipEase website in {args.output}.")
    if not args.admob_publisher_id:
        print("app-ads.txt not generated: provide the verified publisher ID later.")

if __name__ == "__main__":
    main()
