#!/bin/bash
# Builds BookScan.app — the bundle carries NSCameraUseContinuityCameraDeviceType
# (without it the iPhone is never enumerated). Apple-native: swiftc only.
# FEATURE-CARD >> bookscan/bookscan.feature
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
APP="$HERE/BookScan.app"
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS"
/bin/cp "$HERE/Info.plist" "$APP/Contents/Info.plist"
/usr/bin/swiftc -O "$HERE/main.swift" "$HERE/../shared/BookScanEngine.swift" -o "$APP/Contents/MacOS/bookscan" \
  -framework AVFoundation -framework Vision -framework CoreImage -framework AppKit -framework CoreText -framework CoreMediaIO
/usr/bin/codesign --force --sign - "$APP" >/dev/null 2>&1 || true
/System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Versions/A/Support/lsregister -f "$APP" >/dev/null 2>&1 || true
bash "$HERE/tests/run.sh" >&2 || { echo "BookScanEngine test FAILED — see above" >&2; exit 1; }
echo "built: $APP"
