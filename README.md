# Hum

A tiny native macOS menu bar player for free music streams. Swift + SwiftUI + AVPlayer. No web view, no Electron.

## Use

- **Click** the menu bar icon: popover with now playing, genres and stations.
- **Right-click** (or Option-click) the icon: play / pause.
- **Media keys** (F7/F8/F9) and Control Center work too.
- **Space** in the popover: play / pause.
- **Viewer window:** open from the popover's window button, Spotlight/Finder, or the Dock icon. Made for full screen / a second screen:
  - At rest: only the album art, centred, and the song name, on a background tinted from the art's main hue.
  - Move the mouse: play/pause, previous, next, volume, stations drawer and full-screen button fade in, then fade out after ~3 s (cursor hides too). While paused they stay up.
  - Keys: Space play/pause, ← / → previous/next, ⌃⌘F full screen, double-click toggles full screen, Esc closes the drawer.
  - Full screen keeps the display awake.
- **Album art:** YouTube thumbnail for Lofi Girl and NCS; iTunes Search cover for radio songs that send "Artist - Title"; SomaFM channel logo as fallback; otherwise the monkey on the genre colour. Art is only fetched while the viewer or popover is open.
- **Logo:** monkey with headphones, drawn in `Sources/Monkey.swift`. `scripts/make_icon.sh` renders `design/*.png` and `Resources/AppIcon.icns`. Menu bar monkey has open eyes while playing, closed when paused.

## Genres and sources

| Genre | Sources |
|---|---|
| Deep Focus | SomaFM (Groove Salad 256k, Deep Space One, Synphaera 256k, ...), Lofi Girl ambient / piano / classical |
| Lofi Beats | Lofi Girl live radios, SomaFM Fluid, I Love Chillhop, Chillhop Coding Radio, Chillofi |
| House Beats | Lofi Girl lofi house, SomaFM Beat Blender, 1.FM Deep House (256k) |
| Dance Beats | Intense Radio (256k), Ibiza Global, Sunshine Live Techno, SomaFM The Trip |
| Bass & DnB | Bassdrive, UK Bass Radio, SomaFM Dub Step Beyond (256k) |
| Synthwave | Nightride FM (320k), Chillsynth, Datawave, Nightwave Plaza, SomaFM Vaporwaves |
| Chill Lounge | SomaFM Lush, Secret Agent, Groove Salad Classic, Illinois Street Lounge |
| Sleep | Lofi Girl sleep radios, SomaFM Drone Zone (256k) |
| NCS | ~190 recent NoCopyrightSounds tracks, shuffled; next = next track |

- **Radio streams** play directly. No extra tools.
- **Lofi Girl and NCS** live on YouTube. Hum uses `yt-dlp` (`brew install yt-dlp`) only to list channels (max twice a day, cached in `~/Library/Caches/site.aviroop.hum`) and to get a direct audio URL when you pick one. The process exits right after. Without `yt-dlp` those entries are hidden.
- **Quality:** SomaFM 256k MP3 where offered, else 128k AAC. Other radios 192 to 320k. Lofi Girl uses YouTube's high audio-only HLS tier. NCS uses 128k AAC (the best YouTube format AVPlayer plays).

## Resource use (M1, measured)

| State | Memory | CPU (one core) |
|---|---|---|
| Playing, popover never opened | ~22 MB | 1 to 2% |
| Popover open | ~41 MB | same |
| After first open (font/icon cache stays) | ~38 to 41 MB, flat over repeated opens | same |
| Viewer window open (1100x720) | ~44 MB | ~1% |
| Paused | stream dropped, no network or decoding | ~0% |

The macOS audio daemon adds about 3% of one core for any player.

## Build

```bash
./build.sh      # build/Hum.app
./install.sh    # build, copy to /Applications, launch
```

Debug: `HUM_PLAY=genre[:index]` starts playback and logs to stderr. `HUM_POPOVER=1` or `HUM_WINDOW=1` (+ `HUM_DRAWER=1`) with `HUM_SNAPSHOT=/path.png HUM_SNAP_AT=secs` saves a PNG. `HUM_RENDER_ASSETS=dir` writes the logo PNGs and exits.
