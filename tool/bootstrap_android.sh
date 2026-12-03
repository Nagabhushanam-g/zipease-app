#!/usr/bin/env bash
# Generates the Android project with the CI-installed Flutter SDK and adds
# ZipEase's Android Storage Access Framework exporter and AdMob TEST config.
set -euo pipefail
cd "$(dirname "$0")/.."

flutter create --no-pub --platforms=android --org=com.zipease --project-name=zipease .

# Replace the generic Flutter launcher icon at every Android density.
# A single committed brand asset ensures the same icon on every CI build.
ICON_SOURCE="platform/android/zipease_icon.png"
python3 - "$ICON_SOURCE" <<'PY'
import struct
import sys
from pathlib import Path

source = Path(sys.argv[1])
raw = source.read_bytes()
if raw[:8] != b"\x89PNG\r\n\x1a\n" or raw[12:16] != b'IHDR':
    raise SystemExit("ZipEase app icon is not a valid PNG")
width, height = struct.unpack(">II", raw[16:24])
if width != height or width < 144:
    raise SystemExit(f"ZipEase launcher icon must be square and at least 144 px, got {width}x{height}")
print(f"Using ZipEase custom launcher icon: {width}x{height}")
PY
for density in mdpi hdpi xhdpi xxhdpi xxxhdpi; do
  install -Dm644 "$ICON_SOURCE" "android/app/src/main/res/mipmap-$density/ic_launcher.png"
done

mkdir -p android/app/src/main/kotlin/com/zipease/zipease
cp platform/android/MainActivity.kt android/app/src/main/kotlin/com/zipease/zipease/MainActivity.kt
mkdir -p android/app/src/main/res/xml
cp platform/android/zipease_share_paths.xml android/app/src/main/res/xml/zipease_share_paths.xml
python3 tool/configure_android.py

echo "Android project configured for ZipEase."
