#!/bin/bash
# Build SayTV — say a word, the Apple TV draws it.
#   ./build.sh            core tests + SayTV.app for the Mac (listens, draws, goes to a TV over AirPlay)
#   ./build.sh --tv       also compile the tvOS app, unsigned (proves it builds)
#   ./build.sh --install  build signed for the Apple TV and install it (TV must be paired, see README)
#
# Card: ../features/saytv.feature. Core tests run FIRST; nothing is built if one fails.
set -e
cd "$(dirname "$0")"
SRC="SayTVCore.swift SayTVServer.swift SayTVModel.swift SayTVView.swift SayTVApp.swift ../shared/SupportHelp.swift"
MACSRC="$SRC SayTVLearning.swift SayTVMac.swift SayTVStory.swift SayTVDecks.swift SayTVProgramme.swift SayTVZoom.swift SayTVTrail.swift ../shared/MarkdownAttributed.swift ../shared/ContinuousDictation.swift"
BUNDLE_ID="org.esaruoho.saytv"

echo "==> Core tests..."
TESTBIN="$(mktemp -d)/saytv-tests"
xcrun swiftc -parse-as-library SayTVCore.swift SayTVLearning.swift saytv-tests.swift -o "$TESTBIN"
"$TESTBIN" || { echo "!! Core tests failed, not building."; exit 1; }

echo "==> SayTV.app (Mac)..."
APP="SayTV.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
xcrun swiftc -O -parse-as-library -target arm64-apple-macos14.0 $MACSRC -o "$APP/Contents/MacOS/SayTV"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>SayTV</string>
<key>CFBundleIdentifier</key><string>org.esaruoho.saytv.mac</string>
<key>CFBundleName</key><string>SayTV</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>CFBundleIconFile</key><string>SayTV</string>
<key>NSBonjourServices</key><array><string>_saytv._tcp</string></array>
<key>NSLocalNetworkUsageDescription</key><string>SayTV finds the SayTV app on your Apple TV and sends it the picture to draw.</string>
<key>NSMicrophoneUsageDescription</key><string>SayTV listens for the word you say (circle, star…) and draws it.</string>
<key>NSSpeechRecognitionUsageDescription</key><string>SayTV turns the word you say into a shape, on this Mac.</string>
</dict></plist>
PLIST
# The icon is drawn by the app itself, every size at its own size, then packed.
ICONSET="$(mktemp -d)/SayTV.iconset"
"$APP/Contents/MacOS/SayTV" --icon "$ICONSET"
mkdir -p "$APP/Contents/Resources"
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/SayTV.icns"
# The stories SayTV can tell (web pages steered by voice, SayTVStory.swift), if any are here.
[ -d stories ] && /bin/cp -R stories "$APP/Contents/Resources/stories"
/bin/cp zoom_gemini.py "$APP/Contents/Resources/zoom_gemini.py"
/bin/cp trail_xanadu.py "$APP/Contents/Resources/trail_xanadu.py"

# A stable signature keeps the microphone / speech permissions across rebuilds (ad-hoc re-asks every time).
ID="$(security find-identity -v -p codesigning | awk -F'"' '/Apple Development/ {print $2; exit}')"
codesign --force --sign "${ID:--}" "$APP" >/dev/null 2>&1 || codesign --force --sign - "$APP"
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
