# ZipEase 1.0.0 — Physical-device release acceptance tests

**Status:** Prepared test protocol; **not** proof that a physical phone has passed.
**Target:** First Google Play internal-testing installation by 24 December 2026; complete critical QA by 27 December.
**App ID:** `com.zipease.zipease`.
**Release source:** Signed production AAB from `.github/workflows/play-aab.yml`, **not** the Play test-ad preflight build.

## Record before testing

- Tester (initials only):
- Test date and time (IST):
- Phone model / Android version:
- Installation source: Play internal testing / direct APK:
- Build version and versionCode:
- Google Play App Signing certificate checked: yes / no / not applicable
- Backup location verified before uninstall or signature migration: yes / no / not applicable

Mark each row **PASS / FAIL / BLOCKED / NOT RUN** and add concise steps or screenshots without personal files.

| ID | Priority | Test case | Expected result | Result / evidence |
| --- | --- | --- | --- | --- |
| T01 | Critical | Launch fresh installation without network | App opens; local ZIP features remain available | |
| T02 | Critical | Create ZIP from 3 files of different types | Correct archive, chosen name, visible in My Files | |
| T03 | Critical | Re-create a ZIP with the same name | Previously saved archive is not overwritten unintentionally | |
| T04 | Critical | Extract a ZIP with nested folders | Exact original folder hierarchy remains accessible | |
| T05 | Critical | Extract a ZIP containing a filename with uppercase/lowercase collision | Unsafe archive is rejected without partial My Files import | |
| T06 | Critical | Extract corrupt/incomplete ZIP | Understandable error; previously saved files remain intact | |
| T07 | High | Extract password-protected ZIP with correct password | Successfully extracts supported encryption format | |
| T08 | High | Enter incorrect password | Clear actionable error, no misleading success | |
| T09 | High | Try RAR/7z as ZIP | Unsupported archive rejected without freezing | |
| T10 | Critical | Extract path-traversal or symbolic-link ZIP sample | Unsafe entries rejected; no file written outside intended directory | |
| T11 | Critical | Hit the 1 GiB expanded-size safety bound | Safe rejection without overwriting existing content | |
| T12 | Critical | Open ZIP with Android Open with / Files app | ZipEase receives selection and handles cancel/return correctly | |
| T13 | High | Open, Share, and Save extracted files | Correct recipient app or document picker; original files remain | |
| T14 | High | Browse My Files; filter and search across multiple imports | Correct source ZIP association and file types shown | |
| T15 | Critical | Export My Files backup and restore it | Expected folder structure recovered; existing files preserved | |
| T16 | Critical | Force-stop/restart after successful import | Saved library remains intact | |
| T17 | Critical | Upgrade via Play internal testing from prior Play build | Existing My Files data survives; new app version installed | |
| T18 | Critical | Compare sideload signing to Play signing before migration | Export backup before uninstall or signature mismatch; no data-loss assumption | |
| T19 | Critical | Play build app permissions and UI | No APK-install permission and no Install APK action | |
| T20 | Critical | Live-ad release with consent unavailable/declined | ZIP functions work and unauthorized ad requests are suppressed | |
| T21 | High | Test ad/privacy choices where required | Consent and privacy options work as configured; do not click live ads | |
| T22 | High | Low storage / denied picker permission | Clear error; app and saved files remain usable | |
| T23 | High | Repeated archive operations and background/foreground | No permanent busy state, crash, or orphaned temporary work | |
| T24 | Critical | Play Console crash, ANR and declaration review | No critical release blocker; Data safety and Ads declarations consistent | |

## Defect log

| ID | Related test | Device / build | Reproduction steps | Severity | Owner | Fixed in | Retest |
| --- | --- | --- | --- | --- | --- | --- | --- |
| | | | | | | | |

## Exit criteria for internal-testing completion

1. All critical tests above pass on a Play-installed, correctly signed production-configuration build.
2. Any unavailable device, storage or account precondition is marked **BLOCKED**, not **PASS**.
3. High-severity issues have a verified fix or explicit documented decision.
4. The public privacy policy and consent behavior match the released SDK.
5. Screenshot assets are authentic, contain no personal content and match the Play build.
6. The final release AAB, signing, package name, target API and versionCode are recorded.
7. Publisher confirms Play Console production-testing eligibility separately; internal QA success alone never grants production access.

## Important precautions

- Avoid sensitive sample data. Use harmless documents, sample pictures and test archives.
- A Google Play App Signing certificate can differ from the sideload signing certificate. **Do not uninstall the existing app without exporting a backup**, because private My Files storage may be deleted.
- The preflight AAB has public Google test ad IDs and is not a production release artifact.
- Testing ZIP bombs, malicious links or dangerous paths should only use controlled harmless samples, preferably on a dedicated test device.

## Evidence links

- APK #87: https://github.com/Nagabhushanam-g/zipease-app/actions/runs/49469532396
- Play preflight #22: https://github.com/Nagabhushanam-g/zipease-app/actions/runs/49469559405
- Screenshot instructions: [PLAY_SCREENSHOT_CAPTURE.md](PLAY_SCREENSHOT_CAPTURE.md)
- Release schedule: [RELEASE_EXECUTION_PLAN_DEC_2026.md](RELEASE_EXECUTION_PLAN_DEC_2026.md)
