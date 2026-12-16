# ZipEase — Google Play Release Checklist (December 2026)

**Project:** ZipEase Android, package `com.zipease.zipease`
**Version:** 1.0.0; production AABs use a monotonic versionCode starting at 100001.
**Build source:** `.github/workflows/play-aab.yml` (manual dispatch only).
**Existing direct APK:** `.github/workflows/build-apk.yml` remains independent.

## Verified in source, not yet verified in Play Console
- ZIP compression/extraction, nested folders, My Files backup/restore and update retention are implemented, with unit tests.
- **Latest verified APK #89** passed Android release CI and smoke/update checks: https://github.com/Nagabhushanam-g/zipease-app/actions/runs/49727380960.
- Production Android projects explicitly target **API 36**.
- Production Android manifest excludes `REQUEST_INSTALL_PACKAGES`; the Play build hides the **Install APK** action. Direct APK users retain that feature.
- Production AdMob app ID and banner/interstitial units must be genuine publisher IDs; the AAB workflow rejects empty IDs and Google's sample IDs.
- Play advertising requests use Google's UMP consent gate; if consent is unavailable, ZIP processing continues but ads do not load.
- The in-app privacy screen can open the public privacy policy webpage once its real HTTPS URL is configured.
- Direct APK builds still use Google's sample ad IDs for testing.
- App processing runs locally, with no ZipEase developer file-upload backend. Users may export/share files through Android's document picker.

**Latest verified Play-format preflight #29** passed on December 16, 2026 after the one-time transient Gradle repository retry safeguard: https://github.com/Nagabhushanam-g/zipease-app/actions/runs/49732597056. The preflight uses test ads and is not the production AAB.

## Automated Play-format preflight (no live ad credentials required)
- The `play-preflight.yml` workflow runs for Android source changes and can be dispatched manually.
- It generates the **Play variant** with Google's public test ad identifiers, builds a signed AAB, checks the required API 36 target and app ID, and inspects the merged Android manifest for restricted permissions.
- The preflight also uses Google's `bundletool` **1.18.2** to generate signed, device-specific APKs from the AAB and installs them on an **Android 16 (API 36) emulator**. It verifies that ZipEase launches, without publishing the test-ad bundle.
- A successful preflight saves a **real Android 16 screenshot** in a review artifact. It may display public test ads and must be reviewed before being used in a Play Store listing. Google Play requires at least two genuine screenshots matching its asset rules.
- The preflight AAB is **not uploaded, distributed or approved for Play publication**. It is only a compile and policy-configuration regression check.
- The separate `play-aab.yml` workflow still requires **your real AdMob identifiers** and validates the final bundle before allowing the upload artifact.
- The production AAB artifact includes `zipease-release-manifest.json` recording Git commit, versionCode, bundle size, and SHA-256. Compare it with `app-release.aab` before uploading to Play.

## Ready-to-deploy privacy website package

The repository now includes `tool/prepare_website.py`, `firebase.json`,
and [website hosting instructions](WEBSITE_HOSTING_SETUP.md).
The generator validates the publisher name, contact email and optional
AdMob publisher ID before creating `hosting/dist/privacy.html` and
`hosting/dist/app-ads.txt`. It does **not** deploy automatically.
Do not publish the privacy page until the account owner approves its
content and verified contact details.

## Publisher action — required BEFORE launching Play AAB workflow

For the exact sequence and which values belong in **repository variables** rather than **secrets**, see [PUBLISHER_SETUP_CHECKLIST.md](PUBLISHER_SETUP_CHECKLIST.md).
1. Create the ZipEase app in your existing **AdMob** account. Link it to its Google Play listing when available.
2. Create the Android **App ID**, **Banner Ad Unit**, and **Interstitial Ad Unit**. In **GitHub → zipease-app → Settings → Secrets and variables → Actions → Repository secrets**, add:
   - `ZIPEASE_ADMOB_APP_ID` in form `ca-app-pub-XXXXXXXXXXXXXXXX~YYYYYYYYYY`
   - `ZIPEASE_ADMOB_BANNER_ID` in form `ca-app-pub-XXXXXXXXXXXXXXXX/YYYYYYYYYY`
   - `ZIPEASE_ADMOB_INTERSTITIAL_ID` in form `ca-app-pub-XXXXXXXXXXXXXXXX/YYYYYYYYYY`
   *Do not reuse Google's public test IDs. Do not post sensitive signing values in issues or chat.*
3. In AdMob **Privacy & messaging**, configure the required consent/privacy messages and confirm they work on test devices before serving real ads.
4. After deploying the privacy website, add a **GitHub Actions repository variable** named `ZIPEASE_PRIVACY_POLICY_URL` at **Settings → Secrets and variables → Actions → Variables**. Use the published HTTPS URL (e.g. `https://YOUR_ZIPEASE_SITE.web.app/privacy.html`). This public URL is not a secret. The production workflow verifies that it is an accessible HTML page identifying ZipEase and adds a direct link to the in-app privacy screen. Never use a placeholder URL.
5. Confirm the existing permanent release-signing secrets remain available: `ZIPEASE_RELEASE_KEYSTORE_BASE64` and `ZIPEASE_RELEASE_PASSWORD`. Keep multiple private backups of the keystore and password.
6. Build the AAB using **GitHub Actions → Build ZipEase Google Play AAB → Run workflow**. If any required AdMob ID or signing value is missing, the workflow intentionally fails **before** publication. Download the `zipease-play-aab-*` artifact after a successful run.
7. Upload the signed `app-release.aab` to the **Google Play internal testing** track. Enable Play App Signing as directed by Play Console. The `.aab` is intended for Play; use direct APK artifacts only for sideload testing.

## Mandatory Play Console and policy steps
- Confirm app name, developer contact, support email, category, country availability and target audience.
- A dedicated ZipEase Firebase Hosting project can be configured through the guarded, manually triggered `publish-website.yml` workflow. It requires the authorized publisher information, separate Firebase credentials, and explicit deployment confirmation.
- Host a **public, HTTPS privacy policy URL** and provide it in Play Console. An in-app privacy information page exists but does not substitute for the hosted policy. The privacy policy must describe Google Mobile Ads, data handled by the SDK, local processing, backups, exports and contact methods. Verify the declaration against the **actual merged Android manifest, dependencies and SDK behavior** before answering the Data safety questionnaire.
- Complete **App content → Data safety**, **Ads**, **Content rating**, **Target audience**, **App access**, and any additional policy declarations shown. Use the [ZipEase Data safety worksheet](PLAY_DATA_SAFETY_WORKSHEET.md) as a review starting point, not final answers. Do not claim the app collects no data when Google advertising SDKs are enabled.
- Prepare a 512 × 512 store icon, a 1024 × 500 feature graphic if requested, and authentic screenshots from the release on a phone. Use accurately branded assets.
- Publish **app-ads.txt** at the root of an authorized publisher website, register that domain appropriately, and verify it in AdMob.
- New personal Google Play developer accounts created after Nov 13, 2023 generally need a closed test with **12 opted-in testers continuously for 14 days** before requesting production access. Check the app's Play Console eligibility; internal testing alone does not meet that requirement.
- Current Google Play new app and update submissions require target API 36+ (Android 16), as of August 31, 2026.

## Android 16 / 16 KiB memory-page validation (new release gate)

- Both the safe Play preflight and the live production AAB workflow now run `tool/verify_16k_elf.py` and its regression tests. The script rejects 64-bit native libraries whose ELF `PT_LOAD` segment alignment is below **16 KiB**. This is **one requirement**, not complete compliance by itself.
- The first newly gated Play preflight is **#33**: https://github.com/Nagabhushanam-g/zipease-app/actions/runs/49737888905. Do not mark it passed until the actual run completes.
- Before upload, also check the final AAB/APK packaging and any Play Console memory-page warning for ZIP alignment / packaging compliance. Do not treat ELF alignment alone as full evidence.
- Keep the existing Android 16 emulator smoke test and production Play-installed physical-device checks. A pass on another API level is not enough to replace the Android 16 test.

## Final release QA on an actual Android phone
- Install the new app via **Play internal testing**. Test create ZIP, extract, encrypted ZIP extraction, nested/empty directories, Open with, Share, Save to device and duplicate filenames.
- Test low-storage and invalid/corrupt/unsafe ZIPs; confirm the 1 GiB extraction safety limit is communicated.
- Create, export and restore a My Files backup, confirming original data remains untouched. Test updating the Play installation to a higher versionCode.
- Check that no **Install APK** control is shown in the Play build and that the final merged manifest does not request `REQUEST_INSTALL_PACKAGES`.
- Verify banner and interstitial test behavior and consent options for relevant regions, respecting AdMob policies; **never click live ads during testing**. Monitor crashes and ANRs in Play Console.
- Validate the app under API 36 target with Android 16 or higher hardware/emulator; existing API 35 CI smoke tests are not sufficient for target 36 behavior.

## Blockers before public production rollout
- Real AdMob IDs, UMP messages, hosted privacy policy, app-ads.txt and Play Console declarations are not yet evidenced as configured.
- No Play AAB artifact has been independently built or installed in a Play internal testing track.
- Physical device/closed test results and production access are not yet verified.

## Official documentation
- Target API: https://support.google.com/googleplay/android-developer/answer/11926878
- New personal account testing: https://support.google.com/googleplay/android-developer/answer/14151465
- Install permission policy: https://support.google.com/googleplay/android-developer/answer/12085295
- UMP Flutter: https://developers.google.com/admob/flutter/privacy
- Privacy and user data: https://support.google.com/googleplay/android-developer/answer/10144311
