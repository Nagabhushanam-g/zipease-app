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

# Capture My Files as a second genuine, unaltered Play-mode screenshot.
# Locate its on-screen accessibility label rather than assuming tap coordinates.
# An empty library is still an honest app screen; never fabricate file contents.
adb shell uiautomator dump /sdcard/zipease-window.xml >/dev/null
adb exec-out cat /sdcard/zipease-window.xml > "$RUNNER_TEMP/zipease-window.xml"
python3 - "$RUNNER_TEMP/zipease-window.xml" <<'PY'
import re
import subprocess
import sys
import xml.etree.ElementTree as ET

root = ET.parse(sys.argv[1]).getroot()
matches = []
for node in root.iter('node'):
    label = node.attrib.get('text', '').strip()
    desc = node.attrib.get('content-desc', '').strip()
    if label == 'My Files' or desc == 'My Files' or desc.startswith('My Files\\n'):
        bounds = node.attrib.get('bounds', '')
        corners = re.fullmatch(r'\\[(\\d+),(\\d+)\\]\\[(\\d+),(\\d+)\\]', bounds)
        if corners:
            x1, y1, x2, y2 = map(int, corners.groups())
            if x2 > x1 and y2 > y1:
                matches.append(((x2-x1)*(y2-y1), (x1+x2)//2, (y1+y2)//2))
if not matches:
    raise SystemExit('::error::My Files accessibility node not found; refusing to label another screenshot as My Files.')
_, x, y = min(matches)
subprocess.run(['adb', 'shell', 'input', 'tap', str(x), str(y)], check=True)
PY
sleep 4
MY_FILES_SCREENSHOT="$GITHUB_WORKSPACE/zipease-play-my-files-android16.png"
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
    raise SystemExit(f'::error::My Files screenshot dimensions out of range: {w}x{h}')
print(f'Captured genuine ZipEase My Files screen: {w}x{h}')
PY

echo "SUCCESS: signed AAB -> device APKs -> API 36 installation and launch."
echo "This is a TEST-ADS preflight only; do not publish the bundle."
