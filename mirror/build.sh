#!/bin/bash
# Build Mirror.app — a piece of glass showing the live screen behind it. Report card: mirror.feature
set -e
cd "$(dirname "$0")"
APP="Mirror.app"; NAME="Mirror"
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
xcrun swiftc -O -parse-as-library Mirror.swift ../shared/SupportHelp.swift -o "$APP/Contents/MacOS/$NAME" \
  -framework AppKit -framework SwiftUI -framework ScreenCaptureKit -framework CoreMedia -framework AVKit -framework WebKit
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Mirror</string>
<key>CFBundleIdentifier</key><string>com.esaruoho.mirror</string>
<key>CFBundleExecutable</key><string>${NAME}</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSAppleEventsUsageDescription</key><string>Mirror copies the real text from Terminal and iTerm2 instead of the OCR guess.</string>
<key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>
<key>NSMicrophoneUsageDescription</key><string>Mirror listens so you can ask the talk show by voice.</string>
<key>NSSpeechRecognitionUsageDescription</key><string>Mirror turns your voice into a question, on this Mac.</string>
<key>NSScreenCaptureUsageDescription</key><string>Mirror shows the screen behind its own glass.</string>
</dict></plist>
PLIST
cp -R web "$APP/Contents/Resources/web"
codesign --force --sign "Apple Development" "$APP" 2>/dev/null || codesign --force --sign - "$APP"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP"
echo "Built $(pwd)/$APP"
