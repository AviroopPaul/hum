import SwiftUI

/// The app window: a now-playing viewer. At rest it shows only the cover art and the song name
/// on a background tinted from the art. Moving the mouse brings up controls and a stations drawer.
struct ViewerView: View {
    @ObservedObject var p: Player
    @ObservedObject var art: ArtStore
    var onChrome: (Bool) -> Void = { _ in }
    var toggleFullScreen: () -> Void = {}

    @State private var chrome = true
    @State private var drawer = false
    @State private var inside = false
    @State private var hideItem: DispatchWorkItem?

    var body: some View {
        let palette = ArtPalette(art.art?.tint ?? NSColor(p.genre.tint))
        let text = NowText(p)
        GeometryReader { geo in
            let stageW = geo.size.width - (drawer ? 360 : 0)
            let titleSize = min(max(geo.size.height * 0.04, 20), 44)
            // Space under the art for title + subtitle, and for the floating controls.
            let textBlock = titleSize * 2.9
            let controlsBlock: CGFloat = 112
            // Same reserve above and below keeps the art dead centre; size never changes on hover.
            let artMaxH = min(geo.size.height * 0.62, geo.size.height - 2 * (textBlock + controlsBlock))
            let artMaxW = stageW * 0.64

            ZStack {
                LinearGradient(colors: [palette.top, palette.bottom], startPoint: .top, endPoint: .bottom)
                    .animation(.easeInOut(duration: 1.0), value: art.art?.key)

                HStack(spacing: 0) {
                    ZStack {
                        ArtFrame(art: art.art, genre: p.genre, maxW: artMaxW, maxH: max(artMaxH, 160))
                            .overlay(alignment: .bottom) {
                                // Title hangs below the art without pushing it off centre.
                                VStack(spacing: 6) {
                                    Text(text.title)
                                        .font(.system(size: titleSize, weight: .bold))
                                        .lineLimit(1)
                                    Text(text.sub)
                                        .font(.system(size: titleSize * 0.42, weight: .medium))
                                        .lineLimit(1)
                                        .opacity(0.72)
                                }
                                // At rest only the art shows. Title comes up with the controls (hover or paused).
                                .opacity(chrome ? 1 : 0)
                                .offset(y: chrome ? 0 : 8)
                                .frame(width: stageW - 96)
                                .fixedSize(horizontal: false, vertical: true)
                                .offset(y: titleSize * 0.8)
                                .alignmentGuide(.bottom) { $0[.top] }
                            }
                    }
                    .frame(width: stageW, height: geo.size.height)
                    .overlay(alignment: .bottom) {
                        // Controls float at the bottom of the screen.
                        ViewerControls(p: p)
                            .padding(.bottom, 34)
                            .opacity(chrome ? 1 : 0)
                            .offset(y: chrome ? 0 : 14)
                            .allowsHitTesting(chrome)
                    }
                    .overlay(alignment: .bottomTrailing) {
                        VolumeControl(p: p)
                            .padding(.trailing, 28).padding(.bottom, 52)
                            .opacity(chrome && !drawer ? 0.85 : 0)
                            .allowsHitTesting(chrome && !drawer)
                    }

                    if drawer {
                        StationsDrawer(p: p, height: geo.size.height) { setDrawer(false) }
                            .frame(width: 360)
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }

                VStack {
                    HStack(spacing: 10) {
                        Spacer()
                        ChromeButton(symbol: drawer ? "xmark" : "music.note.list", help: "Stations") { setDrawer(!drawer) }
                        ChromeButton(symbol: "arrow.up.left.and.arrow.down.right", help: "Full screen") { toggleFullScreen() }
                    }
                    .padding(.top, 14).padding(.trailing, drawer ? 376 : 16)
                    Spacer()
                }
                .opacity(chrome ? 1 : 0)
                .allowsHitTesting(chrome)
            }
            .foregroundStyle(.white)
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active: inside = true; poke()
                case .ended: inside = false; scheduleHide(after: 1.0)
                }
            }
            .onTapGesture(count: 2) { toggleFullScreen() }
        }
        .environment(\.colorScheme, .dark)
        .ignoresSafeArea()
        .frame(minWidth: 560, minHeight: 460)
        .onAppear {
            if ProcessInfo.processInfo.environment["HUM_DRAWER"] != nil { drawer = true }
            poke()
        }
        .onExitCommand { if drawer { setDrawer(false) } }
        // Paused (from anywhere: button, menu bar, media key): bring controls up and keep them.
        // Playing again: let them fade after the usual quiet spell.
        .onChange(of: p.isPlaying) { _, playing in
            if playing { scheduleHide(after: 2.8) } else { poke() }
        }
    }

    private func setDrawer(_ open: Bool) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) { drawer = open }
        poke()
    }

    /// Mouse moved: show controls, then hide them again after a quiet spell.
    private func poke() {
        if !chrome {
            withAnimation(.easeOut(duration: 0.25)) { chrome = true }
            onChrome(true)
        }
        scheduleHide(after: drawer ? 8 : 2.8)
    }

    private func scheduleHide(after t: TimeInterval) {
        hideItem?.cancel()
        let w = DispatchWorkItem {
            guard p.isPlaying else { return }  // never hide controls while paused
            withAnimation(.easeInOut(duration: 0.6)) { chrome = false; drawer = false }
            onChrome(false)
            if inside { NSCursor.setHiddenUntilMouseMoves(true) }
        }
        hideItem = w
        DispatchQueue.main.asyncAfter(deadline: .now() + t, execute: w)
    }
}

/// Title + subtitle for the current thing: song name first, artist and station second.
@MainActor
struct NowText {
    let title: String
    let sub: String

    init(_ p: Player) {
        guard let c = p.current else { title = "Hum"; sub = "Pick a station"; return }
        if let raw = p.trackTitle {
            // Radio titles often carry tags after " | ": keep only the first part.
            let t = raw.components(separatedBy: " | ")[0]
            let parts = t.components(separatedBy: " - ")
            if parts.count >= 2 {
                title = parts.dropFirst().joined(separator: " - ")
                sub = parts[0] + "  ·  " + c.name
            } else {
                title = t; sub = c.name
            }
            return
        }
        if !c.isLive {
            let parts = c.name.components(separatedBy: " - ")
            title = parts.count >= 2 ? parts.dropFirst().joined(separator: " - ") : c.name
            sub = (parts.count >= 2 ? parts[0] + "  ·  " : "") + c.detail
            return
        }
        title = c.name
        sub = p.errorText ?? (p.isLoading ? "Tuning in…" : c.detail)
    }
}

// MARK: Art

private let placeholderMonkey = Monkey.image(size: 400, tile: false)

struct ArtFrame: View {
    let art: Artwork?
    let genre: Genre
    let maxW: CGFloat
    let maxH: CGFloat

    var body: some View {
        let aspect = art?.aspect ?? 1
        let w = min(maxW, maxH * aspect)
        let h = w / aspect
        ZStack {
            if let a = art {
                Image(nsImage: a.image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fill)
            } else {
                LinearGradient(colors: [genre.tint, genre.tint.opacity(0.6)], startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(nsImage: placeholderMonkey)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .padding(h * 0.16)
            }
        }
        .frame(width: w, height: h)
        .clipShape(RoundedRectangle(cornerRadius: max(10, h * 0.025), style: .continuous))
        .shadow(color: .black.opacity(0.45), radius: 32, y: 16)
        .id(art?.key ?? "none")
        .transition(.opacity)
        .animation(.easeInOut(duration: 0.5), value: art?.key)
    }
}

// MARK: Controls

private struct ViewerControls: View {
    @ObservedObject var p: Player

    var body: some View {
        HStack(spacing: 22) {
                ChromeButton(symbol: "backward.fill", size: 18, help: "Previous (←)") { p.previous() }
                    .keyboardShortcut(.leftArrow, modifiers: [])
                Button(action: p.toggle) {
                    ZStack {
                        Circle().fill(.white).frame(width: 64, height: 64)
                            .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
                        if p.isLoading {
                            ProgressView().controlSize(.small).tint(.black)
                        } else {
                            Image(systemName: p.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 24, weight: .bold))
                                .foregroundStyle(.black)
                                .offset(x: p.isPlaying ? 0 : 2)
                        }
                    }
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.space, modifiers: [])
                .help("Play / pause (Space)")
                ChromeButton(symbol: "forward.fill", size: 18, help: "Next (→)") { p.next() }
                    .keyboardShortcut(.rightArrow, modifiers: [])
        }
    }
}

private struct VolumeControl: View {
    @ObservedObject var p: Player

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: p.volume == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill").font(.system(size: 12))
            Slider(value: $p.volume, in: 0...1).frame(width: 130).tint(.white)
        }
    }
}

private struct ChromeButton: View {
    let symbol: String
    var size: CGFloat = 14
    var help: String = ""
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .semibold))
                .frame(width: size * 2.8, height: size * 2.8)
                .background(Circle().fill(.white.opacity(hover ? 0.24 : 0.12)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
        .onHover { hover = $0 }
    }
}

// MARK: Stations drawer

private struct StationsDrawer: View {
    @ObservedObject var p: Player
    let height: CGFloat
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(nsImage: placeholderMonkey).resizable().frame(width: 22, height: 22)
                Text("Stations").font(.system(size: 15, weight: .bold))
                Spacer()
            }
            GenreGrid(p: p)
            StationList(p: p, maxHeight: max(160, height - 380))
            Spacer(minLength: 0)
            VolumeControl(p: p).opacity(0.85)
        }
        .padding(.horizontal, 18)
        .padding(.top, 58)
        .padding(.bottom, 18)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(.ultraThinMaterial)
        .overlay(alignment: .leading) { Rectangle().fill(.white.opacity(0.08)).frame(width: 1) }
    }
}
