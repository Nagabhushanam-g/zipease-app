#!/usr/bin/env bash
# Run under android-emulator-runner, where each script line is executed separately.
# All conditions are run by this single Bash process.
set -euo pipefail
PACKAGE="com.zipease.zipease"
APK="smoke-apk/app-release.apk"
LOG="zipease-launch.log"

test -s "$APK" || { echo "::error::APK artifact missing"; exit 1; }

# A successful "adb install -r" is the key regression test: Android itself
# rejects signing-key mismatches and downgrades. No uninstall/pm clear is used.
BASELINE="upgrade-baseline/app-release.apk"
if [[ -s "$BASELINE" ]]; then
  echo "Installing the previous permanently signed ZipEase APK..."
  adb install "$BASELINE"

  old_info="$(adb shell dumpsys package "$PACKAGE")"
  old_code="$(printf '%s\n' "$old_info" | sed -n 's/.*versionCode=\([0-9][0-9]*\).*/\1/p' | head -1)"
  first_install="$(printf '%s\n' "$old_info" | sed -n 's/.*firstInstallTime=//p' | head -1 | tr -d '\r')"
  [[ -n "$old_code" ]] || { echo "::error::Cannot read baseline versionCode"; exit 1; }
  [[ -n "$first_install" ]] || { echo "::error::Cannot read original installation timestamp"; exit 1; }

  # Google APIs emulator images often allow adb root. When permitted,
  # write a sentinel into the app's PRIVATE files directory and prove that
  # the update has not erased it. Do not rely on root being available.
  can_read_private=false
  root_response="$(adb root 2>&1 || true)"
  if [[ "$root_response" == *"restarting adbd as root"* ||
        "$root_response" == *"adbd is already running as root"* ]]; then
    adb wait-for-device
    marker="/data/user/0/$PACKAGE/files/zipease-upgrade-sentinel.txt"
    if adb shell "mkdir -p /data/user/0/$PACKAGE/files && printf '%s' 'ZIP_EASE_DATA_RETAINED' > '$marker'"; then
      can_read_private=true
    fi
  fi

  echo "Updating ZipEase WITHOUT uninstalling or clearing app data..."
  adb install -r "$APK"

  new_info="$(adb shell dumpsys package "$PACKAGE")"
  new_code="$(printf '%s\n' "$new_info" | sed -n 's/.*versionCode=\([0-9][0-9]*\).*/\1/p' | head -1)"
  next_install="$(printf '%s\n' "$new_info" | sed -n 's/.*firstInstallTime=//p' | head -1 | tr -d '\r')"
  [[ -n "$new_code" && "$new_code" -gt "$old_code" ]] || {
    echo "::error::APK versionCode did not increase ($old_code -> $new_code)"
    exit 1
  }
  [[ "$first_install" == "$next_install" ]] || {
    echo "::error::Android installation timestamp changed; app was reinstalled"
    exit 1
  }

  if [[ "$can_read_private" == true ]]; then
    actual="$(adb shell "cat '$marker'" | tr -d '\r')"
    [[ "$actual" == "ZIP_EASE_DATA_RETAINED" ]] || {
      echo "::error::App-private data did not survive APK upgrade"
      exit 1
    }
    echo "Private app data sentinel survived the APK update."
  else
    echo "Note: adb root unavailable. APK update and unchanged firstInstallTime verified; private-file sentinel skipped."
  fi
  echo "Signed in-place APK upgrade passed: versionCode $old_code -> $new_code"
else
  echo "No previous signed APK artifact available; testing clean installation."
  adb install -r "$APK"
fi

adb logcat -c
echo "Starting ZipEase..."
# am start -W can time out on a slow emulator. Verify the actual process.
adb shell am start -W -n "$PACKAGE/.MainActivity" || true
sleep 15
adb logcat -d > "$LOG" || true
adb exec-out screencap -p > zipease-launch.png || true
echo "Foreground activity state:"
adb shell dumpsys activity activities | grep -E "ResumedActivity|topResumedActivity|mResumedActivity|mFocusedApp" | tail -20 || true

if ! adb shell pidof "$PACKAGE" >/dev/null 2>&1; then
  echo "::error::ZipEase process exited during cold start"
  grep -E "FATAL EXCEPTION|AndroidRuntime|flutter|$PACKAGE" "$LOG" | tail -160 || true
  exit 1
fi

# Process alive is insufficient if no ZipEase activity is displayed.
ACTIVITY_INFO="$(adb shell dumpsys activity activities || true)"
if ! echo "$ACTIVITY_INFO" | grep -E "(ResumedActivity|topResumedActivity|mResumedActivity).*$PACKAGE" >/dev/null; then
  WINDOW_INFO="$(adb shell dumpsys window || true)"
  if ! echo "$WINDOW_INFO" | grep -E "mCurrentFocus.*$PACKAGE|mFocusedApp.*$PACKAGE" >/dev/null; then
    echo "::error::ZipEase process exists but no ZipEase activity is resumed"
    grep -E "FATAL EXCEPTION|AndroidRuntime|flutter|$PACKAGE" "$LOG" | tail -160 || true
    exit 1
  fi
fi
# Verify Android exposes ZipEase as an eligible ZIP ACTION_VIEW target.
# This detects missing Open with manifest registrations in future releases.
echo "Checking Android ZIP Open with registration..."
VIEW_HANDLERS="$(adb shell cmd package query-activities --brief -a android.intent.action.VIEW -t application/zip -d content://com.android.externalstorage.documents/document/primary%3ADownload%2Fsample.zip || true)"
echo "$VIEW_HANDLERS"
if ! echo "$VIEW_HANDLERS" | grep -F "$PACKAGE" >/dev/null; then
  echo "::error::ZipEase is not registered as a ZIP Open with activity."
  exit 1
fi
for MIME in application/zip application/x-zip-compressed application/octet-stream; do
  echo "Validating ZipEase VIEW for $MIME..."
  RESULT="$(adb shell cmd package query-activities --brief -a android.intent.action.VIEW -t "$MIME" -d content://com.android.externalstorage.documents/document/primary%3ADownload%2Fsample.zip || true)"
  if ! echo "$RESULT" | grep -F "$PACKAGE" >/dev/null; then
    echo "::error::Missing ZipEase ZIP Open with handler for $MIME"
    exit 1
  fi
  echo "Validating ZipEase SEND for $MIME..."
  RESULT="$(adb shell cmd package query-activities --brief -a android.intent.action.SEND -t "$MIME" || true)"
  if ! echo "$RESULT" | grep -F "$PACKAGE" >/dev/null; then
    echo "::error::Missing ZipEase ZIP Share handler for $MIME"
    exit 1
  fi
done
echo "ZipEase startup, in-place APK update (when baseline available), ZIP Open with, and ZIP Share registrations passed."
