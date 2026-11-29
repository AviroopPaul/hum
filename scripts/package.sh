#!/bin/bash
# Builds a universal Hum.app and zips it for a GitHub release: dist/Hum-<version>.zip
set -euo pipefail
cd "$(dirname "$0")/.."
./build.sh
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" build/Hum.app/Contents/Info.plist)
mkdir -p dist
rm -f "dist/Hum-$VERSION.zip"
ditto -c -k --keepParent build/Hum.app "dist/Hum-$VERSION.zip"
shasum -a 256 "dist/Hum-$VERSION.zip"
