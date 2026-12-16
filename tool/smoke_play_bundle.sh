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

# Check actual APK ZIP alignment in addition to the AAB's ELF segment
# alignment. bundletool emits device-specific base and split APKs.
# Android's official 16 KiB guidance specifies zipalign -c -P 16 -v 4.
ZIPALIGN="$(find "${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/opt/android-sdk}}/build-tools" -maxdepth 2 -type f -name zipalign | sort -V | tail -1)"
if [[ -z "$ZIPALIGN" || ! -x "$ZIPALIGN" ]]; then
  echo "::error::Android SDK zipalign tool is missing."
  exit 1
fi
mapfile -t APK_ENTRIES < <(unzip -Z1 "$APKS" | grep -E '[.]apk$' || true)
if [[ "${#APK_ENTRIES[@]}" -eq 0 ]]; then
  echo "::error::bundletool produced no APK entries for ZIP alignment checks."
  exit 1
fi
for index in "${!APK_ENTRIES[@]}"; do
  entry="${APK_ENTRIES[$index]}"
  extracted="$RUNNER_TEMP/zipease-page-alignment-${index}.apk"
  unzip -p "$APKS" "$entry" > "$extracted"
  if ! "$ZIPALIGN" -c -P 16 -v 4 "$extracted" > "$RUNNER_TEMP/zipease-zipalign-${index}.log" 2>&1; then
    tail -60 "$RUNNER_TEMP/zipease-zipalign-${index}.log"
    echo "::error::16 KiB ZIP alignment failed for generated APK: $entry"
    exit 1
  fi
  echo "16 KiB ZIP alignment verified: $entry"
done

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

# Capture a genuine screen from the Android 16 Play-mode test build.
# This may include test advertising; it is for review, not automatic publication.
SCREENSHOT="$GITHUB_WORKSPACE/zipease-play-home-android16.png"
adb exec-out screencap -p > "$SCREENSHOT"
python3 - "$SCREENSHOT" <<'PY'
from pathlib import Path
import struct
import sys
p = Path(sys.argv[1])
raw = p.read_bytes()
if raw[:8] != bytes.fromhex('89504e470d0a1a0a') or raw[12:16] != b'IHDR':
    raise SystemExit('::error::Android screenshot is not a PNG.')
w, h = struct.unpack('>II', raw[16:24])
if min(w, h) < 320 or max(w, h) > 3840:
    raise SystemExit(f'::error::Screenshot dimensions out of range: {w}x{h}')
print(f'Captured actual Android 16 ZipEase screen: {w}x{h}')
PY

# Attempt a second authentic screen, but do not fail the app-launch validation
# when Android's accessibility hierarchy omits Flutter's My Files label.
# Never present a home-screen duplicate as the My Files screen.
MY_FILES_SCREENSHOT="$GITHUB_WORKSPACE/zipease-play-my-files-android16.png"
if adb shell uiautomator dump /sdcard/zipease-window.xml >/dev/null 2>&1 && \
   adb exec-out cat /sdcard/zipease-window.xml > "$RUNNER_TEMP/zipease-window.xml"; then
  if python3 - "$RUNNER_TEMP/zipease-window.xml" <<'PY'
import re
import subprocess
import sys
import xml.etree.ElementTree as ET
root = ET.parse(sys.argv[1]).getroot()
matches = []
for node in root.iter('node'):
    label = node.attrib.get('text', '').strip()
    desc = node.attrib.get('content-desc', '').strip()
    # Flutter may merge the title and subtitle into one semantics label.
    if label == 'My Files' or desc == 'My Files' or desc.startswith(('My Files\\n', 'My Files, ')):
        bounds = node.attrib.get('bounds', '')
        corners = re.fullmatch(r'\\[(\\d+),(\\d+)\\]\\[(\\d+),(\\d+)\\]', bounds)
        if corners:
            x1, y1, x2, y2 = map(int, corners.groups())
            if x2 > x1 and y2 > y1:
                matches.append(((x2-x1)*(y2-y1), (x1+x2)//2, (y1+y2)//2))
if not matches:
    print('My Files node not exposed by emulator accessibility; optional capture skipped.')
    sys.exit(2)
_, x, y = min(matches)
subprocess.run(['adb', 'shell', 'input', 'tap', str(x), str(y)], check=True)
PY
  then
    sleep 4
    adb exec-out screencap -p > "$MY_FILES_SCREENSHOT"
    python3 - "$MY_FILES_SCREENSHOT" <<'PY'
from pathlib import Path
import struct
import sys
p = Path(sys.argv[1])
raw = p.read_bytes()
if raw[:8] != bytes.fromhex('89504e470d0a1a0a') or raw[12:16] != b'IHDR':
    raise SystemExit('::error::My Files screenshot is not a PNG.')
w, h = struct.unpack('>II', raw[16:24])
if min(w, h) < 320 or max(w, h) > 3840:
    raise SystemExit(f'::error::My Files screenshot dimensions invalid: {w}x{h}')
print(f'Captured actual second Android screen: {w}x{h}')
PY
  else
    echo "::warning::Optional My Files screenshot not available; home screenshot and app-launch validation remain valid."
    rm -f "$MY_FILES_SCREENSHOT"
  fi
else
  echo "::warning::Android accessibility dump unavailable; optional My Files screenshot skipped."
fi

echo "SUCCESS: signed AAB -> device APKs -> API 36 installation and launch."
echo "This is a TEST-ADS preflight only; do not publish the bundle."
 || true)
if [[ "${#APK_ENTRIES[@]}" -eq 0 ]]; then
  echo "::error::bundletool produced no APK entries for ZIP alignment checks."
  exit 1
fi
for index in "${!APK_ENTRIES[@]}"; do
  entry="${APK_ENTRIES[$index]}"
  extracted="$RUNNER_TEMP/zipease-page-alignment-${index}.apk"
  unzip -p "$APKS" "$entry" > "$extracted"
  if ! "$ZIPALIGN" -c -P 16 -v 4 "$extracted" > "$RUNNER_TEMP/zipease-zipalign-${index}.log" 2>&1; then
    tail -60 "$RUNNER_TEMP/zipease-zipalign-${index}.log"
    echo "::error::16 KiB ZIP alignment failed for generated APK: $entry"
    exit 1
  fi
  echo "16 KiB ZIP alignment verified: $entry"
done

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

# Capture a genuine screen from the Android 16 Play-mode test build.
# This may include test advertising; it is for review, not automatic publication.
SCREENSHOT="$GITHUB_WORKSPACE/zipease-play-home-android16.png"
adb exec-out screencap -p > "$SCREENSHOT"
python3 - "$SCREENSHOT" <<'PY'
from pathlib import Path
import struct
import sys
p = Path(sys.argv[1])
raw = p.read_bytes()
if raw[:8] != bytes.fromhex('89504e470d0a1a0a') or raw[12:16] != b'IHDR':
    raise SystemExit('::error::Android screenshot is not a PNG.')
w, h = struct.unpack('>II', raw[16:24])
if min(w, h) < 320 or max(w, h) > 3840:
    raise SystemExit(f'::error::Screenshot dimensions out of range: {w}x{h}')
print(f'Captured actual Android 16 ZipEase screen: {w}x{h}')
PY

# Attempt a second authentic screen, but do not fail the app-launch validation
# when Android's accessibility hierarchy omits Flutter's My Files label.
# Never present a home-screen duplicate as the My Files screen.
MY_FILES_SCREENSHOT="$GITHUB_WORKSPACE/zipease-play-my-files-android16.png"
if adb shell uiautomator dump /sdcard/zipease-window.xml >/dev/null 2>&1 && \
   adb exec-out cat /sdcard/zipease-window.xml > "$RUNNER_TEMP/zipease-window.xml"; then
  if python3 - "$RUNNER_TEMP/zipease-window.xml" <<'PY'
import re
import subprocess
import sys
import xml.etree.ElementTree as ET
root = ET.parse(sys.argv[1]).getroot()
matches = []
for node in root.iter('node'):
    label = node.attrib.get('text', '').strip()
    desc = node.attrib.get('content-desc', '').strip()
    # Flutter may merge the title and subtitle into one semantics label.
    if label == 'My Files' or desc == 'My Files' or desc.startswith(('My Files\\n', 'My Files, ')):
        bounds = node.attrib.get('bounds', '')
        corners = re.fullmatch(r'\\[(\\d+),(\\d+)\\]\\[(\\d+),(\\d+)\\]', bounds)
        if corners:
            x1, y1, x2, y2 = map(int, corners.groups())
            if x2 > x1 and y2 > y1:
                matches.append(((x2-x1)*(y2-y1), (x1+x2)//2, (y1+y2)//2))
if not matches:
    print('My Files node not exposed by emulator accessibility; optional capture skipped.')
    sys.exit(2)
_, x, y = min(matches)
subprocess.run(['adb', 'shell', 'input', 'tap', str(x), str(y)], check=True)
PY
  then
    sleep 4
    adb exec-out screencap -p > "$MY_FILES_SCREENSHOT"
    python3 - "$MY_FILES_SCREENSHOT" <<'PY'
from pathlib import Path
import struct
import sys
p = Path(sys.argv[1])
raw = p.read_bytes()
if raw[:8] != bytes.fromhex('89504e470d0a1a0a') or raw[12:16] != b'IHDR':
    raise SystemExit('::error::My Files screenshot is not a PNG.')
w, h = struct.unpack('>II', raw[16:24])
if min(w, h) < 320 or max(w, h) > 3840:
    raise SystemExit(f'::error::My Files screenshot dimensions invalid: {w}x{h}')
print(f'Captured actual second Android screen: {w}x{h}')
PY
  else
    echo "::warning::Optional My Files screenshot not available; home screenshot and app-launch validation remain valid."
    rm -f "$MY_FILES_SCREENSHOT"
  fi
else
  echo "::warning::Android accessibility dump unavailable; optional My Files screenshot skipped."
fi

echo "SUCCESS: signed AAB -> device APKs -> API 36 installation and launch."
echo "This is a TEST-ADS preflight only; do not publish the bundle."
