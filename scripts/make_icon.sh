#!/bin/bash
# Renders the monkey logo from Sources/Monkey.swift into design/ and Resources/AppIcon.icns.
set -euo pipefail
cd "$(dirname "$0")/.."
./build.sh >/dev/null
mkdir -p design
HUM_RENDER_ASSETS="$PWD/design" build/Hum.app/Contents/MacOS/Hum
SET=$(mktemp -d)/Hum.iconset; mkdir -p "$SET"
for s in 16 32 128 256 512; do
  sips -z $s $s design/icon-1024.png --out "$SET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) design/icon-1024.png --out "$SET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$SET" -o Resources/AppIcon.icns
echo "Icon written to Resources/AppIcon.icns"
