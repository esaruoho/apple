#!/bin/bash
# Build SpittingImage.app — talk to the archive's people, get answers back.
# Apple-native: SwiftUI + AppKit + AVFoundation + Speech, xcrun swiftc, no Xcode.
# Backend: `convey spit` (~/work/convey/convey/spitting.py). Safe to re-run.
# REPORT-CARD >> spitting-image.feature
set -e
cd "$(dirname "$0")"
APP="SpittingImage.app"; NAME="SpittingImage"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
echo "==> Compiling Swift..."
xcrun swiftc -O -parse-as-library SpittingImage.swift ../shared/SupportHelp.swift ../shared/Dictation.swift \
    -o "$APP/Contents/MacOS/$NAME" -framework SwiftUI -framework AppKit -framework AVFoundation -framework AVKit -framework Speech
echo "==> Icon..."
[ -f SpittingImage.icns ] || python3 scripts/make-icon.py
/bin/cp SpittingImage.icns "$APP/Contents/Resources/SpittingImage.icns"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>${NAME}</string>
    <key>CFBundleDisplayName</key><string>Spitting Image</string>
    <key>CFBundleIdentifier</key><string>com.esaruoho.spittingimage</string>
    <key>CFBundleExecutable</key><string>${NAME}</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>CFBundleIconFile</key><string>SpittingImage</string>
    <key>NSMicrophoneUsageDescription</key><string>Spitting Image listens only while the mic button is on, so you can speak your question.</string>
    <key>NSSpeechRecognitionUsageDescription</key><string>Your spoken question is turned into text on this Mac.</string>
    <key>NSAppTransportSecurity</key><dict>
        <key>NSExceptionDomains</key><dict>
            <key>cloudcitymacmini</key><dict><key>NSExceptionAllowsInsecureHTTPLoads</key><true/></dict>
            <key>cloudcity</key><dict><key>NSExceptionAllowsInsecureHTTPLoads</key><true/></dict>
        </dict>
    </dict>
    <key>NSHumanReadableCopyright</key><string>Apple skill — esaruoho/apple</string>
</dict>
</plist>
PLIST
plutil -lint "$APP/Contents/Info.plist" >/dev/null
SIGN_ID=$(security find-identity -v -p codesigning 2>/dev/null | awk '/Apple Development:|Developer ID Application:|AppleToolbox Local Signing/ {print $2; exit}')
codesign --force --sign "${SIGN_ID:--}" "$APP" 2>&1 | sed 's/^/    /'
if [ "$1" = "--install" ]; then
    rm -rf "/Applications/$APP"; /bin/cp -R "$APP" /Applications/
    /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "/Applications/$APP"
    echo "==> Installed /Applications/$APP"
fi
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$(pwd)/$APP"
echo "==> Built: $(pwd)/$APP"
