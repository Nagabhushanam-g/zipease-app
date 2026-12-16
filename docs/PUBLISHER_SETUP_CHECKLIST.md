# ZipEase 1.0.0 — Publisher setup and release handoff

**Prepared 16 December 2026.** This is an action checklist, not confirmation that the accounts or website are configured.
**Developer project:** `Nagabhushanam-g/zipease-app`.
**Android application ID:** `com.zipease.zipease`.
**Verified CI:** APK #89 and Play test-ad preflight #29 passed. **Neither is a live-ad Play production AAB**.

## Step 1 — Separate Firebase Hosting (target: 17–18 December)

1. In https://console.firebase.google.com/, create a **new** project with a unique project ID starting `zipease-`. Enable **Hosting**. Never select the existing DocUtils Pro Firebase project.
2. Review the proposed public privacy policy and approve the *exact public* developer/publisher name and support email. Do not publish placeholder values.
3. In GitHub repository **Settings → Secrets and variables → Actions → Variables**, add:
   - `ZIPEASE_FIREBASE_PROJECT_ID` — exact dedicated `zipease-...` project ID.
   - `ZIPEASE_PUBLISHER_NAME` — approved public developer name.
   - `ZIPEASE_SUPPORT_EMAIL` — approved public support email.
   - `ZIPEASE_ADMOB_PUBLISHER_ID` — **optional** `pub-<16 digits>`; do not add a placeholder.
4. In GitHub **Actions → Secrets**, add `ZIPEASE_FIREBASE_SERVICE_ACCOUNT_JSON` containing the project-specific Firebase Hosting deployment service account credential. Store credential securely and use only this project; never commit or paste it into issues/chat.
5. Review `hosting/dist` generation and run the **manual** [Publish ZipEase privacy website](https://github.com/Nagabhushanam-g/zipease-app/actions/workflows/publish-website.yml) workflow with confirmation `PUBLISH_ZIPEASE` **only after** approving the contents and destination.
6. Open the verified **real Hosting URL** in an anonymous browser and confirm the privacy policy shows ZipEase and the approved contact. Normally it is `https://<project-id>.web.app/privacy.html`. Do not assume the URL without verifying the deployed site.
7. Set public Actions **variable** `ZIPEASE_PRIVACY_POLICY_URL` to the exact verified HTTPS privacy URL. The production AAB workflow will check it is reachable.
8. If AdMob is not set up, publish privacy first: **do not** invent an `app-ads.txt` publisher ID. Later add the authorized ID and manually redeploy.

## Step 2 — AdMob (target: 19–20 December)

1. In your publisher-controlled AdMob account, create a new **Android ZipEase app**. Record its live **App ID** `ca-app-pub-…~…`.
2. Create a **Banner** ad unit and an **Interstitial** ad unit, each with unique live `ca-app-pub-…/…` IDs.
3. Put the three IDs into GitHub Actions **repository secrets** (not variables):
   - `ZIPEASE_ADMOB_APP_ID`
   - `ZIPEASE_ADMOB_BANNER_ID`
   - `ZIPEASE_ADMOB_INTERSTITIAL_ID`
4. In AdMob **Privacy & messaging**, configure UMP consent messaging as applicable to the audience and countries, and test it using approved test devices without clicking live ads.
5. Find the genuine publisher ID in AdMob (`pub-<16 digits>`), put it in Actions **variable** `ZIPEASE_ADMOB_PUBLISHER_ID`, and manually redeploy the website. Verify the exact text at `https://<actual-hosting-domain>/app-ads.txt` and in AdMob's ownership checks.
6. The production AAB workflow checks the app and ad-unit IDs use one publisher and blocks Google's public test publisher IDs. Configured secrets alone are **not** evidence of ads or consent functioning on a phone.

## Step 3 — Play Console (target: 21–24 December)

1. Create Google Play app **ZipEase**, package `com.zipease.zipease`. Confirm the developer name, support contact, target countries, audience and access details.
2. Review [Play store listing draft](PLAY_STORE_LISTING_DRAFT.md), app icon and optional feature graphic. Capture **at least two authentic** ZipEase phone screenshots, verify the UI, and exclude personal file content and inappropriate ad views.
3. Complete the actual Play Console **Ads**, **Data safety**, **Target audience**, **Content rating**, **App access** and other prompted declarations; compare them with the final Google Mobile Ads SDK behavior and privacy policy.
4. Confirm existing release-key secrets `ZIPEASE_RELEASE_KEYSTORE_BASE64` and `ZIPEASE_RELEASE_PASSWORD` are still configured. **Do not rotate** the established key without investigating installation/update consequences.
5. Manually run [Build ZipEase Google Play AAB](https://github.com/Nagabhushanam-g/zipease-app/actions/workflows/play-aab.yml) after live AdMob secrets and the public privacy URL are ready.
6. Download its `zipease-play-aab-...` artifact; verify `app-release.aab` matches the SHA-256 in `zipease-release-manifest.json` and record its versionCode and Git commit.
7. Upload the AAB through **Google Play internal testing**. Check Play App Signing; a Play-installed app may use a different signing certificate than a sideloaded APK. **Export My Files backup before uninstall or migration**.
8. Complete the [physical device QA matrix](PHYSICAL_DEVICE_QA_MATRIX.md) using a Play-installed build before requesting release.
9. Check whether this developer account requires **12 opted-in closed testers for at least 14 consecutive days** before requesting production access. The minimum time starts from actual tester opt-ins, not the scheduled start date. Production access and Google review are external gates.

## Decision record — remaining blockers

| Gate | Current evidence | State |
| --- | --- | --- |
| APK smoke/update CI | Successful #89 | Verified |
| Signed Play *test-ad* preflight | Successful #29 | Verified |
| Dedicated Firebase project and approved HTTPS privacy policy | No project ID or public URL established | **Pending** |
| Production AdMob IDs, UMP consent and ownership verification | No public production verification established | **Pending** |
| Authentic Play screenshots | Second screenshot still outstanding | **Pending** |
| Final production signed AAB and checksum | Workflow prepared; no live run evidenced | **Pending** |
| Play Console testing and 24-case real-device QA | No results evidenced | **Pending** |
| Closed-test eligibility and Google review | Not evidenced | **Pending** |

**Critical distinction:** Prepared CI, guides and checklists do not deploy Firebase Hosting, register AdMob, upload to Play Console or prove a Play-installed production app works.

## Reference links

- [Firebase Hosting setup](WEBSITE_HOSTING_SETUP.md)
- [Play production release guide](GOOGLE_PLAY_RELEASE.md)
- [Dated release plan](RELEASE_EXECUTION_PLAN_DEC_2026.md)
- [Real-device QA matrix](PHYSICAL_DEVICE_QA_MATRIX.md)
- [APK #89](https://github.com/Nagabhushanam-g/zipease-app/actions/runs/49727380960)
- [Play preflight #29](https://github.com/Nagabhushanam-g/zipease-app/actions/runs/49732597056)
