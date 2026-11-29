import SwiftUI

struct PopoverView: View {
    @ObservedObject var p: Player
    @ObservedObject var art: ArtStore
    var openWindow: () -> Void = {}

    var body: some View {
        VStack(spacing: 14) {
            NowPlaying(p: p, art: art)
            GenreGrid(p: p)
            StationList(p: p)
            Footer(p: p, openWindow: openWindow)
        }
        .padding(14)
        .frame(width: 340)
    }
}

// MARK: Now playing

private struct NowPlaying: View {
    @ObservedObject var p: Player
    @ObservedObject var art: ArtStore

    var body: some View {
        let g = p.genre
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Group {
                    if let a = art.art {
                        Image(nsImage: a.image).resizable().aspectRatio(contentMode: .fill)
                    } else {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(g.tint.gradient)
                            .overlay(Image(systemName: g.symbol)
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundStyle(.white))
                    }
                }
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(g.name.uppercased())
                            .font(.system(size: 10, weight: .bold))
                            .kerning(0.6)
                            .foregroundStyle(g.tint)
                        if p.current?.isLive ?? false, p.isPlaying {
                            Text("LIVE")
                                .font(.system(size: 8, weight: .heavy))
                                .padding(.horizontal, 4).padding(.vertical, 1)
                                .background(Capsule().fill(Color.red.opacity(0.85)))
                                .foregroundStyle(.white)
                        }
                    }
                    Text(p.current?.name ?? "Pick a vibe")
                        .font(.system(size: 14, weight: .semibold))
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(p.errorText == nil ? Color.secondary : Color.orange)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .help(subtitle)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 18) {
                IconButton(symbol: "backward.fill", size: 15) { p.previous() }
                Button(action: p.toggle) {
                    ZStack {
                        Circle().fill(g.tint.gradient).frame(width: 42, height: 42)
                        if p.isLoading {
                            ProgressView().controlSize(.small).tint(.white)
                        } else {
                            Image(systemName: p.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(.white)
                                .offset(x: p.isPlaying ? 0 : 1.5)
                        }
                    }
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.space, modifiers: [])
                IconButton(symbol: "forward.fill", size: 15) { p.next() }
            }

            HStack(spacing: 8) {
                Image(systemName: "speaker.fill").font(.system(size: 10)).foregroundStyle(.secondary)
                Slider(value: $p.volume, in: 0...1).controlSize(.small).tint(g.tint)
                Image(systemName: "speaker.wave.3.fill").font(.system(size: 10)).foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(g.tint.opacity(0.10)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(g.tint.opacity(0.18)))
    }

    private var subtitle: String {
        if let e = p.errorText { return e }
        if let t = p.trackTitle { return t }
        if let c = p.current { return p.isLoading ? "Tuning in…" : c.detail }
        return "Choose a genre below"
    }
}

// MARK: Genres

struct GenreGrid: View {
    @ObservedObject var p: Player
    private let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        LazyVGrid(columns: cols, spacing: 8) {
            ForEach(p.genres) { g in
                GenreTile(genre: g, selected: g.id == p.genreID) { p.select(genre: g) }
            }
        }
    }
}

private struct GenreTile: View {
    let genre: Genre
    let selected: Bool
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: genre.symbol).font(.system(size: 15, weight: .semibold))
                Text(genre.name).font(.system(size: 11, weight: .medium)).lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .foregroundStyle(selected ? Color.white : genre.tint)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(selected ? AnyShapeStyle(genre.tint.gradient)
                               : AnyShapeStyle(Color.primary.opacity(hover ? 0.09 : 0.05))))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}

// MARK: Stations

struct StationList: View {
    @ObservedObject var p: Player
    var maxHeight: CGFloat = 190

    var body: some View {
        let g = p.genre
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(g.id == "ncs" ? "TRACKS" : "STATIONS")
                    .font(.system(size: 10, weight: .bold)).kerning(0.6).foregroundStyle(.secondary)
                Spacer()
                Text("\(g.stations.count)").font(.system(size: 10, weight: .medium)).foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 4)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(g.stations) { s in
                            StationRow(station: s, tint: g.tint, isCurrent: s == p.current,
                                       isPlaying: p.isPlaying && s == p.current) { p.play(s) }
                                .id(s.id)
                        }
                    }
                }
                .frame(height: min(CGFloat(g.stations.count) * 38, maxHeight))
                .onAppear { if let c = p.current { proxy.scrollTo(c.id, anchor: .center) } }
                .onChange(of: p.current) { _, c in
                    if let c { withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(c.id, anchor: .center) } }
                }
            }
        }
    }
}

private struct StationRow: View {
    let station: Station
    let tint: Color
    let isCurrent: Bool
    let isPlaying: Bool
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(isCurrent ? tint : Color.primary.opacity(0.08)).frame(width: 22, height: 22)
                    Image(systemName: isPlaying ? "speaker.wave.2.fill" : (station.isLive ? "dot.radiowaves.left.and.right" : "music.note"))
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(isCurrent ? Color.white : Color.secondary)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(station.name).font(.system(size: 12, weight: isCurrent ? .semibold : .regular)).lineLimit(1)
                    Text(station.detail).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6).padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isCurrent ? tint.opacity(0.12) : Color.primary.opacity(hover ? 0.06 : 0)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}

// MARK: Footer

private struct Footer: View {
    @ObservedObject var p: Player
    let openWindow: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Toggle("Open at login", isOn: Binding(get: { p.launchAtLogin }, set: { p.launchAtLogin = $0 }))
                .toggleStyle(.switch).controlSize(.mini).font(.system(size: 11))
            Spacer()
            if p.refreshing {
                ProgressView().controlSize(.mini)
                Text("Updating Lofi Girl + NCS").font(.system(size: 10)).foregroundStyle(.secondary)
            } else if YT.path == nil {
                Text("brew install yt-dlp for Lofi Girl + NCS")
                    .font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
            }
            IconButton(symbol: "macwindow", size: 11) { openWindow() }.help("Open Hum window")
            IconButton(symbol: "power", size: 11) { NSApp.terminate(nil) }.help("Quit")
        }
        .padding(.horizontal, 4)
    }
}

private struct IconButton: View {
    let symbol: String
    var size: CGFloat = 13
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .semibold))
                .frame(width: size * 2.2, height: size * 2.2)
                .background(Circle().fill(Color.primary.opacity(hover ? 0.09 : 0)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary.opacity(0.8))
        .onHover { hover = $0 }
    }
}
