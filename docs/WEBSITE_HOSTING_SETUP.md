# ZipEase Privacy Website and app-ads.txt Hosting

This repository includes a small **static website generator** for the Google Play privacy-policy link, a support homepage, and optional AdMob `app-ads.txt`. It is **not yet deployed**. It never accepts placeholder publisher or contact information and refuses Google's public test publisher ID.

## Before generating the website

Confirm and approve the exact public developer/publisher name, public contact email, and Google AdMob publisher ID. The latter is a `pub-` followed by 16 digits, not the Android AdMob application ID or an ad unit. The intended target audience, advertising disclosures and Google Play Data safety responses must be reviewed against the actual SDK version before making the privacy policy public.

## Generate the files

On Windows PowerShell, with Python installed, from the repository root:

```powershell
python tool/prepare_website.py --publisher "YOUR APPROVED PUBLISHER NAME" --email "YOUR_PUBLIC_SUPPORT_EMAIL" --admob-publisher-id "pub-YOUR16DIGITS"
```

Before AdMob is configured, omit `--admob-publisher-id`: the generator creates the privacy website but intentionally **does not create app-ads.txt**. It also deletes any app-ads.txt created by an earlier generation, so you cannot accidentally reuse an old publisher ID.

Outputs are written to `hosting/dist/` and include:
- `index.html` (basic developer website)
- `privacy.html` (privacy policy with public publisher name and contact)
- `styles.css` and `icon.png`
- `app-ads.txt` **only** when a valid, non-test publisher ID is supplied

Run its tests:

```powershell
python -m unittest discover -s tool -p "test_prepare_website.py"
```

## Optional, manual Firebase Hosting deployment through GitHub

A manually triggered deployment workflow is available at `.github/workflows/publish-website.yml`. It does nothing without explicit confirmation and the settings listed below. **You can deploy the approved privacy website before setting up AdMob**: leave `ZIPEASE_ADMOB_PUBLISHER_ID` unset, and the workflow will deploy only the site and privacy page, without `app-ads.txt`. After AdMob supplies the genuine publisher ID, set the variable and manually rerun the workflow to add the authorized `app-ads.txt`. It only accepts a dedicated **new Firebase project ID starting with `zipease-`**, preventing deployment to the existing DocUtils Pro project.

Set these public GitHub Actions **repository variables** (Settings → Secrets and variables → Actions → Variables):

- `ZIPEASE_FIREBASE_PROJECT_ID`: your dedicated `zipease-...` Firebase project.
- `ZIPEASE_PUBLISHER_NAME`: approved public developer name.
- `ZIPEASE_SUPPORT_EMAIL`: approved public support email.
- `ZIPEASE_ADMOB_PUBLISHER_ID`: **optional until advertising setup**; when available, use the actual AdMob publisher ID (`pub-...`), not the app or ad unit ID.

Set the protected GitHub Actions **repository secret** `ZIPEASE_FIREBASE_SERVICE_ACCOUNT_JSON` to the JSON credential of a Google Cloud service account authorized to deploy Firebase Hosting **only in this ZipEase project**. Do not commit this file. The workflow verifies that the credential's `project_id` equals the selected dedicated project.

Run **GitHub Actions → Publish ZipEase privacy website (manual only) → Run workflow**, typing `PUBLISH_ZIPEASE` in the confirmation input. The workflow validates publisher details, generates the public files, deploys only Firebase Hosting, and checks the published privacy-policy URL. It checks the `app-ads.txt` URL only after a real AdMob publisher ID has been configured.

The workflow cannot deploy until all credentials and approved details have been configured. Firebase recommends Application Default Credentials for CI. Documentation: https://firebase.google.com/docs/cli

## Deploy separately using Firebase Hosting

1. Use a dedicated Firebase project or an explicitly configured dedicated **Hosting site** for ZipEase. **Do not deploy over the DocUtils Pro or another application's existing default hosting site**, since a default-site deployment could replace existing website files.
2. In the repository directory, sign in with `firebase login` (or use an already authenticated Google Cloud Shell).
3. After generating and reviewing `hosting/dist/privacy.html`, deploy:

```powershell
firebase deploy --only hosting --project YOUR_ZIPEASE_FIREBASE_PROJECT_ID
```

The repository's `firebase.json` publishes files from `hosting/dist`. No Hosting project ID or credential is committed.

4. Verify all URLs in an anonymous browser:

```text
https://YOUR_ZIPEASE_FIREBASE_PROJECT_ID.web.app/
https://YOUR_ZIPEASE_FIREBASE_PROJECT_ID.web.app/privacy.html
https://YOUR_ZIPEASE_FIREBASE_PROJECT_ID.web.app/app-ads.txt
```

The last URL exists only after passing the real publisher ID. In Firebase multi-site configurations, the domain may differ; use the exact hosting URL returned by Firebase.

5. Add the public privacy-policy URL to Google Play Console and the public website URL to the app's Developer website field. AdMob uses the appropriate store listing or website ownership information to discover the root `app-ads.txt` file; follow its validation steps. Check that the root file content exactly matches the AdMob account instructions.
6. Once the public policy is online, verify that its statements match your production package, consent flow and AdMob configuration. **Generate a new site and redeploy** when policy or publisher details change.

## Google Play and AdMob links

- [Play privacy requirements](https://support.google.com/googleplay/android-developer/answer/10144311)
- [AdMob app-ads.txt setup](https://support.google.com/admob/answer/9363762)
- [Google Mobile Ads privacy](https://developers.google.com/admob/flutter/privacy)

**Status:** Generated files and local tests do not imply a public website is online. Publication and official AdMob verification must be done from the publisher-controlled accounts.
