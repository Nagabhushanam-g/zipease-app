# ZipEase 1.0.0 — Google Play Data safety declaration worksheet

**Status:** Draft for publisher review. This is **not a submitted form** and must not be copied into Play Console without checking the actual final AAB and the current Google Mobile Ads / UMP SDK versions.

**Reviewed:** December 11, 2026
**Android package:** `com.zipease.zipease`
**App version:** 1.0.0, targetSdk 36 for Play builds.
**Current source:** `pubspec.yaml` contains `google_mobile_ads: ^9.2.0` and the Google UMP flow through `google_mobile_ads`. ZipEase processes ZIP entries in local app storage, permits user-initiated sharing/export, and uses no app-account login and no developer-owned archive upload server.

## Before starting the Google Play form

1. Build the **final** Play AAB with your live AdMob identifiers and approved HTTPS privacy-policy URL; don't use the test-ad preflight for final disclosure.
2. Confirm the resolved **native Android Google Mobile Ads SDK**, UMP consent implementation, Android merged permissions and SDK versions. Google updates SDK disclosures; this worksheet is a starting point only.
3. Confirm the selected target audience, countries, ad-personalization/consent settings, and whether any newly added SDKs introduce more collection.
4. Reconcile this worksheet with the public privacy policy, the Google Play Ads declaration, and any current Google Play prompts.

## Initial review of data flows

| App feature or SDK | Data flow | Likely disclosure decision to review |
| --- | --- | --- |
| ZIP creation, extraction, folder browsing and saved archive metadata | Local storage, selected through Android's picker | On-device processing alone is **not** off-device collection for Data safety. |
| Backup/restore of My Files | Local ZIP archive and user-selected export/import destination | Normally local; if user explicitly sends it to a third party, verify Google's user-initiated transfer exception. |
| Share/Open with other Android apps | Explicit Android share action | Evaluate the user-initiated sharing exception and any receiving app behavior. |
| Google Mobile Ads | Data is transferred from the device to Google/advertising partners | **Collects and shares data**; do **not** answer “No data collected”. |
| Google User Messaging Platform (UMP) | Consent and privacy messaging | Verify its own current SDK details and any additional disclosures. |
| Launching the public privacy policy in a browser | External Android browser handles the HTTPS site | Do not confuse external browser navigation with the app uploading ZIP content. |

## Google Mobile Ads SDK — types to evaluate

Google's Android disclosure documentation says the Mobile Ads SDK automatically collects/shares the following categories for advertising, analytics and fraud prevention:

| Google's disclosed SDK information | Google Play data-safety category to examine | Notes for the publisher |
| --- | --- | --- |
| IP address; may be used to approximate location | **Location → Approximate location** (assess per actual SDK configuration) | Verify how data is handled and disclosed under Google's current rules, especially if SDK location processing is disabled. |
| App launches, taps, video views and other product interactions | **App activity → App interactions** | Advertising measurement/analytics and fraud prevention. |
| Crash logs, app launch time, hang rate and performance diagnostics | **App info and performance → Crash logs; Diagnostics** | Check whether these subcategories are transmitted by the version in use. |
| Android advertising ID, app-set ID and potentially device/account identifiers | **Device or other IDs** | Review current manifest permissions, limited ads, and advertising ID controls. |

**Do not infer that every category is always required or always optional.** Verify the specific SDK configuration and respond to each field in Play Console. Google describes Mobile Ads SDK network transmission as encrypted in transit with TLS; check whether *all* other included network SDKs behave likewise before selecting the app-wide answer.

## Play Console questions — proposed review, not final answers

- **Does the app collect or share user data?** Plan to answer **Yes** for the ad-supported Play variant. Ads and SDK transmission count even without a ZipEase developer server.
- **Is all collected data encrypted in transit?** Google reports TLS for the Google Mobile Ads SDK; inspect any other active SDKs and the final release configuration before answering.
- **Does the app provide a way to request data deletion?** There is no ZipEase account, and app-private files can be cleared through the Android app/storage controls. The publisher must decide how to represent deletion requests and third-party ad data; do not promise developer deletion of data that only Google holds.
- **Data types, shared/collected, purpose, required/optional, ephemeral:** Complete separately for each selected category and according to actual behavior, privacy region and available consent choices. Google has specific exceptions (service provider, user-initiated share, etc.); do not assume every transfer has the same declaration.
- **Advertising:** ZipEase includes Google Mobile Ads in the Play variant; answer the Play Console Ads question accurately.
- **App access:** The current ZipEase app does not require an account or login, but review the final bundle for any access restrictions.
- **Target audience:** Publisher selection required. Do not silently reuse an age rating or age audience from another app.
- **Privacy policy:** Provide the published, reachable URL from `ZIPEASE_PRIVACY_POLICY_URL`, not the GitHub draft or local filename.

## Official references (re-check immediately before Play submission)

1. Google Mobile Ads Android disclosure: https://developers.google.com/admob/android/privacy/play-data-disclosure
2. Google Play Data safety questionnaire, definitions and exceptions: https://support.google.com/googleplay/android-developer/answer/10787469
3. Google Play User Data policy: https://support.google.com/googleplay/android-developer/answer/10144311
4. Google Mobile Ads UMP in Flutter: https://developers.google.com/admob/flutter/privacy
5. GitHub production checklist: https://github.com/Nagabhushanam-g/zipease-app/issues/1

**Release gate:** The Data safety form must be based on the final published Android package, SDK configuration, privacy policy, and Play Console questionnaire. Store-listing screenshots and internal test results do not validate these disclosures.
