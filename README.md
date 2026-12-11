# ZipEase — ZIP & Unzip for Android

A Flutter Android application that creates and extracts ZIP archives on the user's device, preserves original folder structures, and manages a local library of created and extracted files.

## Current features

- Create named ZIPs, extract ZIPs (including password-protected ZIPs when the password is known).
- Browse extracted directories, categorize and search saved files, open/share/export with Android's document picker.
- Preserve original nested folders and empty folders; export one file, subfolder or an entire extraction.
- Back up **My Files** to a portable ZIP and restore by adding fresh sessions without overwriting existing ones.
- Local processing with no ZipEase developer file-upload server. Advertisements require internet access and relevant consent.
- Guard against common unsafe ZIP paths, links and oversized extractions (1 GiB uncompressed limit).
- Keep the same Android application ID: `com.zipease.zipease`.

ZipEase handles ZIP, not RAR or 7z. Password-protected ZIP creation is not implemented.

## Development APK

The regular GitHub Actions workflow `build-apk.yml` builds a permanently signed APK using Google's public **test AdMob IDs**. It retains only the newest 10 successful APK artifacts and checks installation/updating on an Android emulator. Download `zipease-apk-<run-number>` from a successful run.

Permanent signing uses GitHub secrets `ZIPEASE_RELEASE_KEYSTORE_BASE64` and `ZIPEASE_RELEASE_PASSWORD`, with the original keystore backed up privately. Never commit it or its password.

## Google Play release preparation

The separate, manually triggered `play-aab.yml` generates a signed `.aab` **only after** real AdMob App ID, Banner Ad Unit and Interstitial Ad Unit secrets are configured. It explicitly targets Android API 36 and excludes the restricted `REQUEST_INSTALL_PACKAGES` permission and the in-app APK installation action. The direct APK continues to support user-initiated APK installation.

- [Google Play checklist and actions](docs/GOOGLE_PLAY_RELEASE.md)
- [Store listing draft](docs/PLAY_STORE_LISTING_DRAFT.md)
- [Play Console Data safety worksheet](docs/PLAY_DATA_SAFETY_WORKSHEET.md)
- [Privacy policy draft](docs/PRIVACY_POLICY_DRAFT.md)
- [Permanent signing instructions](docs/ANDROID_SIGNING_SETUP.md)
- [Launcher icon details](docs/APP_ICON.md)
- [Safe, manual Firebase Hosting deployment](.github/workflows/publish-website.yml)

## Privacy website and AdMob app-ads.txt

The repo includes a static privacy-policy and app-ads.txt website generator, but **nothing is published automatically**. The generator requires the approved public publisher name and support email, and rejects Google's sample AdMob publisher ID. Use a dedicated Firebase Hosting site to avoid replacing another app's website.

See [ZipEase Hosting Setup](docs/WEBSITE_HOSTING_SETUP.md) for generation, tests, deployment and validation.

**Production has not been published or approved.** Real AdMob identifiers, UMP consent messages, hosted privacy policy, app-ads.txt, Play Console forms, Play testing and device QA remain prerequisites.

## Local development

Run the Android project generator after installing Flutter and Android SDK:

```bash
bash tool/bootstrap_android.sh
flutter pub get
dart format lib test
flutter analyze
flutter test
```

For local non-production testing, use a debug build. Release builds need the private release signing key configured as described above.
