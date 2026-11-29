<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="Hum icon: a monkey wearing headphones">
</p>

<h1 align="center">Hum</h1>

<p align="center">
  A tiny, native macOS menu bar player for free music streams.<br>
  SomaFM, Lofi Girl, NCS and more, sorted by mood. <b>15 MB idle. About 1 to 2.5% of one CPU core while playing.</b>
</p>

<p align="center">
  <a href="https://github.com/AviroopPaul/hum/releases/latest"><img alt="Download" src="https://img.shields.io/github/v/release/AviroopPaul/hum?label=download&color=E9725A"></a>
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-1B1E28">
  <img alt="Universal" src="https://img.shields.io/badge/Apple%20Silicon%20%2B%20Intel-universal-1B1E28">
  <img alt="Swift" src="https://img.shields.io/badge/Swift-SwiftUI%20%2B%20AppKit-F05138">
  <a href="LICENSE"><img alt="MIT License" src="https://img.shields.io/badge/license-MIT-3DA639"></a>
</p>

<p align="center">
  <img src="docs/viewer-idle.jpg" alt="Hum full-screen viewer at rest: only the album art, centred on a background tinted from the art" width="820">
</p>

## Why Hum

- **Native and small.** Swift, AppKit, SwiftUI and AVPlayer. No Electron, no web view, no background services.
- **Free music, sorted by mood.** Deep Focus, Lofi Beats, House Beats, Dance Beats, Bass & DnB, Synthwave, Chill Lounge, Sleep and NCS.
- **Lives in the menu bar.** One click to change genre or station. Right-click to pause.
- **A full-screen viewer for a second screen.** Only the album art at rest, on a background tinted from the art. The song name and controls appear when you move the mouse or pause.
- **High quality by default.** The highest bitrate each station offers, up to 320k.
- **No account, no tracking.** It plays public streams. Nothing else.

## Screenshots

| Viewer, on mouse move | Stations drawer | Menu bar popover |
|---|---|---|
| <img src="docs/viewer-controls.jpg" alt="Viewer with playback controls showing over an NCS track" width="300"> | <img src="docs/viewer-drawer.jpg" alt="Viewer with the stations drawer open on House Beats" width="300"> | <img src="docs/popover.png" alt="Menu bar popover with now playing, genre tiles and station list" width="160"> |

The menu bar icon is a small monkey: eyes open while playing <img src="design/menubar-playing.png" height="16" alt="">, asleep when paused <img src="design/menubar-paused.png" height="16" alt="">.

## Install

1. **Download** `Hum-1.0.1.zip` from the [latest release](https://github.com/AviroopPaul/hum/releases/latest) and unzip it.
2. **Move** `Hum.app` to `/Applications`.
3. **Open it the first time.** Hum is not notarized by Apple, so macOS blocks the first launch. Either:
   - open **System Settings > Privacy & Security**, scroll down, and click **Open Anyway** next to Hum, or
   - run this once in Terminal:

     ```bash
     xattr -dr com.apple.quarantine /Applications/Hum.app
     ```
4. **Optional, for Lofi Girl and NCS:** install [yt-dlp](https://github.com/yt-dlp/yt-dlp). Without it, those stations are hidden and everything else works.

   ```bash
   brew install yt-dlp
   ```

Requires macOS 14 Sonoma or later. Runs natively on Apple Silicon and Intel.

## Using it

| Where | Action | What it does |
|---|---|---|
| Menu bar icon | Click | Open the popover: now playing, genres, stations |
| Menu bar icon | Right-click or Option-click | Play / pause |
| Anywhere | Media keys, Control Center | Play / pause, next, previous |
| Popover | Window button | Open the full-screen viewer |
| Viewer | Move the mouse | Show the song name, controls and the stations button. They fade after about 3 s, and stay while paused |
| Viewer | Space, ← / → | Play / pause, previous / next |
| Viewer | ⌃⌘F or double-click | Toggle full screen (the display stays awake in full screen) |
| Viewer | Esc | Close the stations drawer |
| Spotlight, Finder, Dock | Open Hum | Show the viewer |

On radio, **next** moves to the next station in the genre. On NCS, it moves to the next track.

## Stations

| Genre | Stations |
|---|---|
| Deep Focus | SomaFM Groove Salad (256k), Deep Space One, Synphaera (256k), Space Station Soma, Mission Control, Lofi Girl ambient, piano and classical radios |
| Lofi Beats | Lofi Girl live radios, SomaFM Fluid, I Love Chillhop, Chillhop Coding Radio, Chillofi |
| House Beats | Lofi Girl lofi house, SomaFM Beat Blender, 1.FM Deep House (256k), 1.FM Deep Tech, Deep House Radio |
| Dance Beats | Intense Radio (256k), Ibiza Global Radio, Sunshine Live Techno, SomaFM The Trip, After Hours |
| Bass & DnB | Bassdrive, UK Bass Radio, SomaFM Dub Step Beyond (256k) |
| Synthwave | Nightride FM (320k), Chillsynth FM, Datawave FM, Nightwave Plaza, SomaFM Vaporwaves |
| Chill Lounge | SomaFM Lush, Secret Agent, Groove Salad Classic, Illinois Street Lounge, Lofi Girl jazz |
| Sleep | Lofi Girl sleep radios, SomaFM Drone Zone (256k), Drone Zone 2 |
| NCS | About 190 recent NoCopyrightSounds releases, shuffled |

- **Radio streams** play directly over HTTP. Station list: [`Sources/Catalog.swift`](Sources/Catalog.swift).
- **Lofi Girl** live radios are listed from the channel's live tab, so new radios appear by themselves.
- **NCS** tracks come from the channel's recent uploads. Shorts and long mixes are skipped.

## Performance

Measured with [`scripts/bench.sh`](scripts/bench.sh) on an Apple M1 (8 GB), macOS 27.2. Each value is a 30 s average after a 12 s warm-up.

| State | Memory | Hum CPU | coreaudiod CPU |
|---|---|---|---|
| Idle in menu bar | 15 MB | 0.0% | 0.0% |
| Playing SomaFM (256k MP3) | 24 MB | 2.5% | 3.7% |
| Playing SomaFM (128k AAC) | 22 MB | 2.0% | 3.6% |
| Playing Lofi Girl (YouTube HLS) | 30 MB | 1.5% | 3.4% |
| Playing NCS track (YouTube AAC) | 23 MB | 1.0% | 3.5% |
| Playing + popover open | 47 MB | 2.4% | 3.0% |
| Playing + viewer window open | 50 MB | 1.5% | 3.4% |

- **Memory** is `phys_footprint`, the number Activity Monitor shows.
- **CPU** is percent of one core. An M1 has eight, so 2% of one core is about 0.25% of the chip.
- **coreaudiod** is the macOS audio daemon. It mixes and outputs sound for every audio app, so any player pays this cost.
- **After you close the popover or viewer**, their views are freed. Memory settles about 15 to 20 MB above the playing number, because macOS keeps its font and icon caches for the life of the app. It does not grow with repeated opens.

### What keeps it light

- **AVPlayer, nothing else.** System decoding and a small 8 s forward buffer for radio.
- **UI only while you look at it.** The popover and viewer are built when opened and torn down when closed.
- **Pause means stop.** Pausing a live stream drops the connection, so there is no network or decoding while paused.
- **No polling.** Track titles arrive as stream metadata. The viewer redraws only when something changes.
- **Art only when visible.** Cover art is fetched only while the popover or viewer is open, decoded at most 900 px, and cached for the last six items.
- **yt-dlp runs briefly.** It runs to list channels (at most twice a day) and to resolve a URL when you pick a YouTube item, then exits.

### Things tried and rejected

- **A larger CoreAudio IO buffer.** It cut coreaudiod work a little, but raised Hum's CPU and doubled its memory.
- **A custom AudioQueue engine.** At best it would save about 0.7% of one core, and it cannot play the YouTube HLS streams.

### Measure it yourself

```bash
./build.sh
scripts/bench.sh 30    # prints the table above for your Mac
```

## Audio quality

- **SomaFM:** 256k MP3 where offered, otherwise 128k AAC, which sounds better than 128k MP3.
- **Other radio:** 128k to 320k as the station sends it.
- **Lofi Girl:** YouTube's high audio-only HLS tier.
- **NCS:** 128k AAC, the best YouTube format AVPlayer plays.
- **No processing.** No EQ, resampling tricks or loudness changes in Hum. Volume is a plain gain.

## Album art and colours

- **Lofi Girl and NCS:** the YouTube thumbnail.
- **Radio:** when a station sends "Artist - Title", Hum looks up the cover on the iTunes Search API and only accepts a match whose artist name agrees.
- **SomaFM fallback:** the channel's logo.
- **Otherwise:** the monkey on the genre's colour.
- **Background:** the most common saturated hue in a 24x24 sample of the art, darkened into a gradient.

## Build from source

Needs the Xcode Command Line Tools with the macOS 14 SDK or later. No Xcode project, no dependencies.

```bash
git clone https://github.com/AviroopPaul/hum.git
cd hum
./install.sh            # builds for your Mac, copies to /Applications, launches
```

| Script | What it does |
|---|---|
| `./build.sh` | Builds `build/Hum.app`, universal by default. `ARCHS=arm64 ./build.sh` for one arch |
| `./install.sh` | Native build, install to `/Applications`, launch |
| `scripts/package.sh` | Universal build zipped to `dist/Hum-<version>.zip` for a release |
| `scripts/bench.sh` | The performance table above |
| `scripts/make_icon.sh` | Renders the logo PNGs and `Resources/AppIcon.icns` from `Sources/Monkey.swift` |

### Code map

| File | Role |
|---|---|
| `Sources/main.swift` | App delegate: menu bar item, popover, viewer window, menus, Dock menu |
| `Sources/Player.swift` | AVPlayer wrapper: play, pause, skip, retries, stream metadata, media keys |
| `Sources/Catalog.swift` | Genres and stations, and how Lofi Girl and NCS entries are sorted into them |
| `Sources/YouTube.swift` | Thin `yt-dlp` wrapper and the channel-list cache |
| `Sources/Art.swift` | Cover art lookup, bounded decoding, dominant colour |
| `Sources/PopoverView.swift` | Menu bar popover UI |
| `Sources/ViewerView.swift` | Full-screen viewer, hover controls, stations drawer |
| `Sources/Monkey.swift` | The logo, drawn in code: app icon, menu bar glyph, placeholder art |

### Debug hooks

Environment variables, useful for screenshots and benchmarks:

- `HUM_PLAY=genre[:index]` starts playback at launch (`none` stays idle) and logs player events to stderr.
- `HUM_POPOVER=1` or `HUM_WINDOW=1` opens the popover or viewer. Add `HUM_DRAWER=1` for the stations drawer.
- `HUM_SNAPSHOT=/path.png` with `HUM_SNAP_AT=seconds` saves a 2x PNG of it, then closes it.
- `HUM_RENDER_ASSETS=/dir` writes the logo PNGs and exits.

## Privacy

- **No accounts, analytics or telemetry.**
- **Network use:** the stream you play; YouTube (through `yt-dlp`) for Lofi Girl and NCS; the iTunes Search API with the current song title, only while the popover or viewer is open; SomaFM logo images.
- **Stored locally:** your last genre, station and volume (UserDefaults) and the YouTube channel lists (`~/Library/Caches/site.aviroop.hum`).

## Credits and notes

- **Music belongs to its creators and broadcasters.** Hum plays their public streams and does not host or download music.
- **SomaFM is listener-supported.** If you enjoy it, [support SomaFM](https://somafm.com/support/).
- **Lofi Girl and NoCopyrightSounds** are their own channels and brands. YouTube content is reached through [yt-dlp](https://github.com/yt-dlp/yt-dlp) for personal listening. Use it within YouTube's terms.
- **Cover art** comes from the iTunes Search API, YouTube thumbnails and SomaFM.

## License

[MIT](LICENSE). Copyright 2026 Aviroop Paul.
