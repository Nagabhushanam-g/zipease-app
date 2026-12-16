# ZipEase 1.0.0 — Release execution plan

**Baseline:** 16 December 2026. **Package:** `com.zipease.zipease`.
**Engineering evidence:** signed APK #87 (success) and Play preflight #22 (success, **public test ads only**).
**Objective:** complete publisher setup and begin Play internal testing by 24 December; finish internal QA by 27 December; target public launch **14–21 January 2027**, conditional on closed-testing applicability and Play review.

## Execution schedule and verifiable acceptance criteria

| Deadline (IST) | Activity | Owner | Complete only when |
| --- | --- | --- | --- |
| **16 Dec** | Freeze v1 scope; confirm APK #87 and preflight #22 | Development | Both runs green; no unverified latest code changes |
| **17 Dec** | Create dedicated `zipease-...` Firebase project, enable Hosting | Publisher | Console shows separate project ID; no changes to DocUtils Pro |
| **18 Dec** | Configure Hosting secret and approved public developer name/email; deploy privacy site | Publisher + development | Public HTTPS `/privacy.html` responds correctly and is reviewed |
| **19 Dec** | Create ZipEase in existing AdMob; obtain live app, banner and interstitial IDs | Publisher | Three IDs stored as GitHub Actions repository **secrets**, never in repo/issues |
| **20 Dec** | Configure UMP messaging; verify live publisher `app-ads.txt` | Publisher + development | Published root TXT matches publisher and is checked in AdMob |
| **21 Dec** | Genuine Play-variant screenshots and store assets | Publisher + development | At least 2 actual app screenshots, icon/feature graphic and descriptions reviewed |
| **22 Dec** | Finish Play Console app-content and privacy declarations | Publisher | Data safety, Ads, Content rating, Target audience, App access completed accurately |
| **23 Dec** | Run `play-aab.yml` with live IDs | Development | Signed production AAB artifact; API 36, permissions and certificate validated |
| **24 Dec** | Play internal testing and real-device install | Publisher + testers | AAB accepted; correct release installed via Play; test evidence recorded |
| **27 Dec** | Complete internal QA and fix release-blocking defects | Development + testers | ZIP/backup/open-with, update, consent, crashes/ANRs checks passed |
| **24 Dec onward, if required** | Begin qualifying Play closed test | Publisher + ≥12 testers | Tester opt-ins recorded; continuously opted in for >=14 days |
| **From 7 Jan 2027, if eligible** | Request production access and submit release | Publisher | Closed test minimum met (if applicable), answers submitted, production access granted |
| **14–21 Jan 2027 (planning only)** | Public launch | Publisher / Google | All compliance gates complete; Google approves release |

## Strict release gates

1. **Do not upload** the `play-preflight.yml` AAB: it contains Google public **test** ad identifiers.
2. Production `play-aab.yml` requires a public approved HTTPS privacy URL, production AdMob app/banner/interstitial IDs from the same publisher, and permanent signing secrets.
3. Firebase deployment is manual and guarded by `PUBLISH_ZIPEASE`, a project ID starting `zipease-` and a matching project-scoped service account. It must **never** affect DocUtils Pro.
4. Store screenshots must be genuine and visually inspected. The Android emulator's optional My Files screenshot has not been verified.
5. Google Play for Android phone apps requires target API **36 or higher** in December 2026. Confirm the final merged release manifest.
6. For personal Play developer accounts created after 13 November 2023, Google requires **at least 12 opted-in testers for 14 consecutive days** before requesting production access. Confirm **this account's** eligibility and timing in Play Console. The date cannot be committed until opt-ins actually begin.
7. Physical Play-installed testing, privacy/consent checks, policy declarations and any required production access approval cannot be inferred from CI success.

## Outstanding evidence / do not mark complete without proof

- Firebase project ID, actual public privacy URL and deployment record.
- AdMob configuration and verified `app-ads.txt`.
- At least two authentic screenshots and store listing approval.
- Google Play Console app creation and completed declarations.
- Production AAB workflow success and upload to the internal testing track.
- Real-device QA report, tester enrolment and account-specific production eligibility.

## Supporting references

- CI APK #87: https://github.com/Nagabhushanam-g/zipease-app/actions/runs/49469532396
- Play preflight #22: https://github.com/Nagabhushanam-g/zipease-app/actions/runs/49469559405
- Hosting setup: [WEBSITE_HOSTING_SETUP.md](WEBSITE_HOSTING_SETUP.md)
- Play checklist: [GOOGLE_PLAY_RELEASE.md](GOOGLE_PLAY_RELEASE.md)
- Screenshots: [PLAY_SCREENSHOT_CAPTURE.md](PLAY_SCREENSHOT_CAPTURE.md)
- Live AdMob workflow: https://github.com/Nagabhushanam-g/zipease-app/actions/workflows/play-aab.yml
- Google Play 12-tester eligibility: https://support.google.com/googleplay/android-developer/answer/14151465
- Google Play target API: https://support.google.com/googleplay/android-developer/answer/11926878
