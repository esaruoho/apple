#!/bin/bash
# Build Canvas.app. Apple-native, no Xcode project. Runs bin/test-canvas first.
set -e
cd "$(dirname "$0")"
../bin/test-canvas
APP="Canvas.app"
mkdir -p "$APP/Contents/MacOS"
xcrun swiftc -O -swift-version 5 -target arm64-apple-macosx14.0 -parse-as-library Canvas.swift ../shared/SupportHelp.swift -o "$APP/Contents/MacOS/Canvas"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Canvas</string>
  <key>CFBundleIdentifier</key><string>com.esaruoho.canvas</string>
  <key>CFBundleExecutable</key><string>Canvas</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSAppleEventsUsageDescription</key><string>Canvas reads your Terminal, iTerm2 and Safari tabs so you can search them, and brings the one you choose to the front.</string>
</dict></plist>
PLIST
plutil -lint "$APP/Contents/Info.plist" >/dev/null
# A stable identity keeps the Accessibility and Automation permissions across rebuilds.
ID=$(security find-identity -v -p codesigning | awk '/Apple Development:|Developer ID Application:|AppleToolbox Local Signing/ {print $2; exit}')
codesign --force --sign "${ID:--}" "$APP"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP"
CANVAS_TEST=rules "$APP/Contents/MacOS/Canvas"
echo "Built $(pwd)/$APP"
