#!/bin/bash
# Measures Hum's memory (phys_footprint) and CPU in common states. Prints a Markdown table.
# Usage: scripts/bench.sh [seconds-per-sample]   (default 30). Needs a built build/Hum.app.
# Lofi Girl and NCS rows need yt-dlp and a filled cache (open Hum once first).
set -uo pipefail
cd "$(dirname "$0")/.."
APP=build/Hum.app/Contents/MacOS/Hum
SECS=${1:-30}
WARM=12

cputime() { ps -o cputime= -p "$1" | awk -F'[:.]' '{print ($1*60+$2)+("0."$3)}'; }
foot() { footprint "$1" 2>/dev/null | grep -m1 -o 'Footprint: [0-9.]* [KMG]B' | sed 's/Footprint: //'; }

run() { # label, env...
  local label=$1; shift
  pkill -x Hum 2>/dev/null; sleep 1
  env "$@" "$APP" >/dev/null 2>&1 &
  local pid=$!
  sleep $WARM
  local a b A B
  a=$(cputime $pid); A=$(cputime "$(pgrep -x coreaudiod)")
  sleep "$SECS"
  b=$(cputime $pid); B=$(cputime "$(pgrep -x coreaudiod)")
  printf '| %s | %s | %.1f%% | %.1f%% |\n' "$label" "$(foot $pid)" \
    "$(echo "($b-$a)/$SECS*100" | bc -l)" "$(echo "($B-$A)/$SECS*100" | bc -l)"
  kill $pid 2>/dev/null; wait $pid 2>/dev/null
}

echo "Machine: $(sysctl -n machdep.cpu.brand_string), $(( $(sysctl -n hw.memsize) / 1073741824 )) GB, macOS $(sw_vers -productVersion). ${SECS}s average after ${WARM}s warm-up."
echo
echo "| State | Memory | Hum CPU | coreaudiod CPU |"
echo "|---|---|---|---|"
run "Idle in menu bar"                          HUM_PLAY=none
run "Playing SomaFM (256k MP3)"                 HUM_PLAY=focus:0
run "Playing SomaFM (128k AAC)"                 HUM_PLAY=chill:0
run "Playing Lofi Girl (YouTube HLS)"           HUM_PLAY=lofi:0
run "Playing NCS track (YouTube AAC)"           HUM_PLAY=ncs:0
run "Playing + popover open"                    HUM_PLAY=focus:0 HUM_POPOVER=1
run "Playing + viewer window open (1100x720)"   HUM_PLAY=lofi:0 HUM_WINDOW=1
pkill -x Hum 2>/dev/null
echo
echo "CPU is percent of one core. coreaudiod is the macOS audio daemon; it does this work for any audio app."
