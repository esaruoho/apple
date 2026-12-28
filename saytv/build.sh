#!/bin/bash
# Build SayTV — say a word, the Apple TV draws it.
#   ./build.sh            core tests + SayTVPreview.app (the same view in a Mac window)
#   ./build.sh --tv       also compile the tvOS app, unsigned (proves it builds)
#   ./build.sh --install  build signed for the Apple TV and install it (TV must be paired, see README)
#
# Card: ../features/saytv.feature. Core tests run FIRST; nothing is built if one fails.
set -e
cd "$(dirname "$0")"
SRC="SayTVCore.swift SayTVServer.swift SayTVView.swift SayTVApp.swift ../shared/SupportHelp.swift"
BUNDLE_ID="org.esaruoho.saytv"

echo "==> Core tests..."
TESTBIN="$(mktemp -d)/saytv-tests"
xcrun swiftc -parse-as-library SayTVCore.swift saytv-tests.swift -o "$TESTBIN"
"$TESTBIN" || { echo "!! Core tests failed, not building."; exit 1; }

echo "==> SayTVPreview.app (Mac)..."
APP="SayTVPreview.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
xcrun swiftc -O -parse-as-library $SRC -o "$APP/Contents/MacOS/SayTVPreview"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>SayTVPreview</string>
<key>CFBundleIdentifier</key><string>org.esaruoho.saytv.preview</string>
<key>CFBundleName</key><string>SayTV Preview</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSBonjourServices</key><array><string>_saytv._tcp</string></array>
<key>NSLocalNetworkUsageDescription</key><string>SayTV Preview listens for the word, like the TV app does.</string>
</dict></plist>
PLIST
codesign --force --sign - "$APP" >/dev/null 2>&1 || true
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP"

if [ "$1" = "--tv" ]; then
    echo "==> tvOS app (unsigned compile check)..."
    xcodebuild -project SayTV.xcodeproj -target SayTV -configuration Debug -sdk appletvos \
        CODE_SIGNING_ALLOWED=NO SYMROOT="$PWD/build" build | tail -3
fi

if [ "$1" = "--install" ]; then
    DEV="$(xcrun devicectl list devices 2>/dev/null | awk '/Apple TV|AppleTV/ && /available|connected/ {print}' | grep -oE '[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}' | head -1)"
    if [ -z "$DEV" ]; then
        echo "!! No paired Apple TV found. Pair it once (README.md, 'Pair the Apple TV'), then run this again."
        exit 2
    fi
    echo "==> tvOS app, signed, for device $DEV..."
    xcodebuild -project SayTV.xcodeproj -target SayTV -configuration Debug -sdk appletvos \
        -allowProvisioningUpdates SYMROOT="$PWD/build" build | tail -3
    echo "==> Installing on the Apple TV..."
    xcrun devicectl device install app --device "$DEV" "build/Debug-appletvos/SayTV.app"
    xcrun devicectl device process launch --device "$DEV" "$BUNDLE_ID"
fi
echo "Done."
