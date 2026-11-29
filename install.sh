#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
ARCHS=$(uname -m) ./build.sh   # native arch only, faster
pkill -x Hum 2>/dev/null && sleep 1 || true
rm -rf /Applications/Hum.app
cp -R build/Hum.app /Applications/Hum.app
open -a /Applications/Hum.app
echo "Installed /Applications/Hum.app"
