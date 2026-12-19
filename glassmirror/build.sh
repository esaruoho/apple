#!/bin/bash
# Build GlassMirror.app — a mirror in a Liquid Glass frame. Report card: glassmirror.feature
set -e
cd "$(dirname "$0")"
APP="GlassMirror.app"; NAME="GlassMirror"
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
xcrun swiftc -O -parse-as-library GlassMirror.swift ../shared/SupportHelp.swift ../shared/BookScanEngine.swift -o "$APP/Contents/MacOS/$NAME" \
  -framework AppKit -framework SwiftUI -framework AVFoundation -framework CoreMediaIO -framework Vision -framework CoreImage -framework CoreText
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>GlassMirror</string>
<key>CFBundleIdentifier</key><string>com.esaruoho.glassmirror</string>
<key>CFBundleExecutable</key><string>${NAME}</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSCameraUseContinuityCameraDeviceType</key><true/>
<key>NSCameraUsageDescription</key><string>GlassMirror shows you, like a mirror.</string>
</dict></plist>
PLIST
codesign --force --sign "Apple Development" "$APP" 2>/dev/null || codesign --force --sign - "$APP"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP"
echo "Built $(pwd)/$APP"
