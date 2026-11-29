#!/bin/bash
# Builds build/Hum.app. Universal (Apple Silicon + Intel) by default.
# Faster local build for your own Mac only:  ARCHS=arm64 ./build.sh
set -euo pipefail
cd "$(dirname "$0")"
VERSION=1.0.1
ARCHS=${ARCHS:-"arm64 x86_64"}
APP=build/Hum.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/obj
cp Resources/AppIcon.icns "$APP/Contents/Resources/"

slices=()
for arch in $ARCHS; do
  swiftc -O -whole-module-optimization -swift-version 5 -target "$arch-apple-macos14.0" \
    -framework AppKit -framework SwiftUI -framework AVFoundation -framework MediaPlayer \
    -framework ServiceManagement Sources/*.swift -o "build/obj/Hum-$arch"
  slices+=("build/obj/Hum-$arch")
done
lipo -create -output "$APP/Contents/MacOS/Hum" "${slices[@]}"
strip -x "$APP/Contents/MacOS/Hum"

cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>site.aviroop.hum</string>
<key>CFBundleName</key><string>Hum</string>
<key>CFBundleDisplayName</key><string>Hum</string>
<key>CFBundleExecutable</key><string>Hum</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>CFBundleVersion</key><string>$VERSION</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSApplicationCategoryType</key><string>public.app-category.music</string>
<key>NSHumanReadableCopyright</key><string>MIT License. Copyright 2026 Aviroop Paul.</string>
<key>LSUIElement</key><true/>
<key>NSAppTransportSecurity</key><dict><key>NSAllowsArbitraryLoadsForMedia</key><true/></dict>
</dict></plist>
PL
codesign --force --sign - "$APP"
echo "Built $APP ($VERSION, $ARCHS)"
