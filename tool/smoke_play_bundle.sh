#!/usr/bin/env bash
# Run on Android 16 (API 36) to validate a Play-mode AAB end-to-end.
set -euo pipefail

PACKAGE="com.zipease.zipease"
AAB="build/app/outputs/bundle/release/app-release.aab"
BUNDLETOOL="$RUNNER_TEMP/bundletool-all-1.18.2.jar"
APKS="$RUNNER_TEMP/zipease-play-test.apks"
PASSWORD_FILE="$RUNNER_TEMP/zipease-bundletool-password.txt"
LOG="$GITHUB_WORKSPACE/zipease-play-preflight-launch.log"

test -s "$AAB" || { echo "::error::Play preflight AAB missing."; exit 1; }
test -s "$ZIPEASE_RELEASE_KEYSTORE_PATH" || {
  echo "::error::Permanent signing key is missing."; exit 1;
}
if [[ -z "$ZIPEASE_RELEASE_PASSWORD" ]]; then
  echo "::error::Permanent signing password is missing."
  exit 1
fi

API="$(adb shell getprop ro.build.version.sdk | tr -d '\r')"
if [[ "$API" != "36" ]]; then
  echo "::error::Expected Android API 36 emulator, got '$API'."
  exit 1
fi

# The released JAR is pinned. Password stays in a private file and is not
# printed or passed as a literal argument.
curl --fail --location --retry 3 --silent --show-error \
  "https://github.com/google/bundletool/releases/download/1.18.2/bundletool-all-1.18.2.jar" \
  --output "$BUNDLETOOL"
test "$(stat -c %s "$BUNDLETOOL")" -gt 5000000 || {
  echo "::error::bundletool download incomplete."
  exit 1
}
umask 077
printf '%s' "$ZIPEASE_RELEASE_PASSWORD" > "$PASSWORD_FILE"

java -jar "$BUNDLETOOL" build-apks \
  --bundle="$AAB" \
  --output="$APKS" \
  --ks="$ZIPEASE_RELEASE_KEYSTORE_PATH" \
  --ks-pass="file:$PASSWORD_FILE" \
  --ks-key-alias="zipease" \
  --mode=default

java -jar "$BUNDLETOOL" install-apks --apks="$APKS"
adb logcat -c
adb shell am start -W -n "$PACKAGE/.MainActivity" || true
sleep 15
adb logcat -d > "$LOG" || true

if ! adb shell pidof "$PACKAGE" >/dev/null 2>&1; then
  echo "::error::ZipEase Play-mode app exited on Android 16."
  grep -E 'FATAL EXCEPTION|AndroidRuntime|com.zipease.zipease' "$LOG" | tail -80 || true
  exit 1
fi

ACTIVITY="$(adb shell dumpsys activity activities || true)"
if ! echo "$ACTIVITY" | grep -E "(ResumedActivity|topResumedActivity|mResumedActivity).*$PACKAGE" >/dev/null; then
  WINDOW="$(adb shell dumpsys window || true)"
  if ! echo "$WINDOW" | grep -E "mCurrentFocus.*$PACKAGE|mFocusedApp.*$PACKAGE" >/dev/null; then
    echo "::error::ZipEase Play-mode activity not foreground on Android 16."
    exit 1
  fi
fi

echo "SUCCESS: signed AAB -> device APKs -> API 36 installation and launch."
echo "This is a TEST-ADS preflight only; do not publish the bundle."
