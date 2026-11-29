#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
APP=build/Hum.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
swiftc -O -whole-module-optimization -swift-version 5 -target arm64-apple-macos14.0 \
  -framework AppKit -framework SwiftUI -framework AVFoundation -framework MediaPlayer \
  -framework ServiceManagement Sources/*.swift -o "$APP/Contents/MacOS/Hum"
strip -x "$APP/Contents/MacOS/Hum"
cat > "$APP/Contents/Info.plist" <<'PL'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>site.aviroop.hum</string>
<key>CFBundleName</key><string>Hum</string>
<key>CFBundleDisplayName</key><string>Hum</string>
<key>CFBundleExecutable</key><string>Hum</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
<key>NSAppTransportSecurity</key><dict><key>NSAllowsArbitraryLoadsForMedia</key><true/></dict>
</dict></plist>
PL
codesign --force --sign - "$APP"
echo "Built $APP"
