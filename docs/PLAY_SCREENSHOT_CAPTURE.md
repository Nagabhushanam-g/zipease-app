# ZipEase — genuine Google Play screenshots

This guide captures actual ZipEase UI on an Android phone (no mockups).
Use the **Play variant** for screenshots whenever possible, so the screens match the
Google Play release. Direct APK builds can contain features not available in the Play
variant (notably APK installation); do **not** present those as Play features.

## Capturing on a Windows computer

1. Install Android SDK Platform Tools; enable USB debugging on the phone.
2. Connect the phone and approve its USB debugging prompt.
3. Install/run the correct ZipEase build and bring the required page into view.
4. In PowerShell, run:

```powershell
adb devices
New-Item -ItemType Directory -Force -Path "$HOME\ZipEase-Play-Screenshots" | Out-Null
adb shell screencap -p /sdcard/zipease-home.png
adb pull /sdcard/zipease-home.png "$HOME\ZipEase-Play-Screenshots\01-home.png"
```

5. On the phone, tap **My Files**. Verify that it displays the real
   screen; if you want a populated example, create/extract a ZIP with harmless
   sample files first, so no personal filenames or documents are visible.
6. Capture the second real screen:

```powershell
adb shell screencap -p /sdcard/zipease-my-files.png
adb pull /sdcard/zipease-my-files.png "$HOME\ZipEase-Play-Screenshots\02-my-files.png"
```

7. Optionally, open a sample extracted folder and capture:

```powershell
adb shell screencap -p /sdcard/zipease-extracted.png
adb pull /sdcard/zipease-extracted.png "$HOME\ZipEase-Play-Screenshots\03-extracted-folder.png"
```

These commands capture PNGs on the phone, then transfer them using `adb pull`, avoiding binary redirection issues in Windows PowerShell 5.1. You can also use the phone’s **Power + Volume Down** screenshot shortcut.

## Review checklist

- Show at least two genuine phone screenshots, ideally Home and My Files.
- Use an actual ZipEase UI; never generate or alter app contents, features,
  labels, ads, or success states.
- Remove personal data **before capture** using harmless sample files, rather
  than editing screenshots to conceal private content.
- Do not capture test advertising or imply that live ads are configured.
- Do not show APK installation actions that are hidden in the Google Play build.
- Confirm images are readable, correctly oriented, and match the release being
  submitted; follow Play Console's current asset requirements.
- Screenshots captured from CI emulators must be visually reviewed. Preflight
  #9 captured a genuine Home image but could not reach My Files by accessibility;
  it did **not** verify two screenshots.

## Release status

Genuine screenshots are store-listing assets, not evidence of production AAB
readiness. The Play test-ad preflight must not be uploaded as a production AAB.
The public privacy policy, authorized app-ads.txt, approved AdMob IDs, and final
signed production AAB are separate launch prerequisites.
