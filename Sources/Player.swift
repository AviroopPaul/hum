import AVFoundation
import Combine
import MediaPlayer
import ServiceManagement
import SwiftUI

@MainActor
final class Player: NSObject, ObservableObject, AVPlayerItemMetadataOutputPushDelegate {
    @Published private(set) var genres: [Genre]
    @Published private(set) var genreID: String
    @Published private(set) var current: Station?
    @Published private(set) var isPlaying = false
    @Published private(set) var isLoading = false
    @Published private(set) var trackTitle: String?
    @Published private(set) var errorText: String?
    @Published private(set) var refreshing = false
    @Published var volume: Float {
        didSet { player?.volume = volume; UserDefaults.standard.set(volume, forKey: "volume") }
    }

    private var player: AVPlayer?
    private var itemObs: NSKeyValueObservation?
    private var timeObs: NSKeyValueObservation?
    private var endObs: NSObjectProtocol?
    private var urls: [String: (URL, Date)] = [:]
    private var token = 0
    private var autoSkips = 0
    private var lastRefresh: Date?

    var genre: Genre { genres.first { $0.id == genreID } ?? genres[0] }

    override init() {
        let d = UserDefaults.standard
        genres = Catalog.build(with: YT.loadCache())
        lastRefresh = YT.loadCache()?.fetched
        genreID = d.string(forKey: "genre") ?? "focus"
        volume = d.object(forKey: "volume") as? Float ?? 0.7
        super.init()
        if let sid = d.string(forKey: "station") {
            current = genres.lazy.flatMap(\.stations).first { $0.id == sid }
        }
        setupRemoteCommands()
    }

    // MARK: Controls

    func select(genre g: Genre) {
        if g.id == genreID, current != nil, genre.stations.contains(current!) {
            if !isPlaying { resume() }
            return
        }
        genreID = g.id
        if let s = g.stations.first { play(s) }
    }

    func play(_ s: Station) {
        if let g = genres.first(where: { $0.stations.contains(s) }) { genreID = g.id }
        token += 1
        let t = token
        current = s
        trackTitle = nil
        errorText = nil
        isPlaying = true
        isLoading = true
        persist()
        publishNowPlaying()

        switch s.source {
        case .stream(let url):
            start(url, live: true)
        case .youtube(let id, let live):
            if let (u, exp) = urls[id], exp > Date().addingTimeInterval(300) {
                start(u, live: live)
                return
            }
            Task {
                let r = await YT.resolve(id: id, live: live)
                guard t == self.token else { return }
                if let (u, exp) = r {
                    self.urls[id] = (u, exp)
                    self.start(u, live: live)
                } else {
                    if live { self.refreshLists(force: true) }
                    self.failed()
                }
            }
        }
    }

    func toggle() { isPlaying ? pause() : resume() }

    func pause() {
        token += 1
        isPlaying = false
        isLoading = false
        if current?.isLive ?? true {
            // Live: drop the item so no data is fetched or decoded while paused.
            player?.replaceCurrentItem(with: nil)
            itemObs = nil
        } else {
            player?.pause()
        }
        publishNowPlaying()
    }

    func resume() {
        guard let s = current ?? genre.stations.first else { return }
        if !s.isLive, player?.currentItem != nil {
            player?.play()
            isPlaying = true
            publishNowPlaying()
        } else {
            play(s)
        }
    }

    func next() { step(1) }
    func previous() { step(-1) }

    private func step(_ by: Int) {
        let list = genre.stations
        guard !list.isEmpty else { return }
        let i = current.flatMap { list.firstIndex(of: $0) } ?? -by
        play(list[(i + by + list.count) % list.count])
    }

    // MARK: Engine

    private func start(_ url: URL, live: Bool) {
        let item = AVPlayerItem(url: url)
        item.preferredForwardBufferDuration = live ? 8 : 20
        if live, ProcessInfo.processInfo.environment["HUM_NOMETA"] == nil {
            let meta = AVPlayerItemMetadataOutput(identifiers: nil)
            meta.setDelegate(self, queue: .main)
            item.add(meta)
        }
        let p = player ?? makePlayer()
        p.replaceCurrentItem(with: item)
        itemObs = item.observe(\.status) { [weak self] item, _ in
            guard item.status == .failed else { return }
            DispatchQueue.main.async { self?.failed() }
        }
        p.play()
    }

    private func makePlayer() -> AVPlayer {
        let p = AVPlayer()
        p.volume = volume
        p.allowsExternalPlayback = false
        timeObs = p.observe(\.timeControlStatus) { [weak self] p, _ in
            let status = p.timeControlStatus
            DispatchQueue.main.async { self?.timeControlChanged(status) }
        }
        endObs = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification, object: nil, queue: .main
        ) { [weak self] note in
            MainActor.assumeIsolated {
                guard let self, (note.object as? AVPlayerItem) === self.player?.currentItem else { return }
                // A live stream that "ends" dropped the connection: reconnect. A track: go next.
                if self.current?.isLive ?? true, let c = self.current { self.play(c) } else { self.next() }
            }
        }
        player = p
        return p
    }

    private func timeControlChanged(_ s: AVPlayer.TimeControlStatus) {
        debugLog("time \(s.rawValue) \(current?.name ?? "-")")
        guard isPlaying else { return }
        isLoading = s == .waitingToPlayAtSpecifiedRate
        if s == .playing {
            autoSkips = 0
            errorText = nil
            prefetchNext()
        }
    }

    private func failed() {
        guard isPlaying, let c = current else { return }
        if case .youtube(let id, _) = c.source { urls[id] = nil }
        errorText = "\(c.name) is unavailable"
        debugLog("failed \(c.name) \(player?.currentItem?.error?.localizedDescription ?? "")")
        isLoading = false
        if autoSkips < 3 {
            autoSkips += 1
            let t = token
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
                guard let self, self.token == t else { return }
                self.next()
            }
        } else {
            autoSkips = 0
            isPlaying = false
            player?.replaceCurrentItem(with: nil)
            publishNowPlaying()
        }
    }

    /// Resolve the next NCS track while this one plays, so skipping is instant.
    private func prefetchNext() {
        guard let c = current, !c.isLive else { return }
        let list = genre.stations
        guard let i = list.firstIndex(of: c) else { return }
        let n = list[(i + 1) % list.count]
        guard case .youtube(let id, false) = n.source, urls[id] == nil else { return }
        Task {
            if let r = await YT.resolve(id: id, live: false) { self.urls[id] = r }
        }
    }

    nonisolated func metadataOutput(_ output: AVPlayerItemMetadataOutput,
                                    didOutputTimedMetadataGroups groups: [AVTimedMetadataGroup],
                                    from track: AVPlayerItemTrack?) {
        let item = groups.first?.items.first {
            $0.identifier?.rawValue == "icy/StreamTitle" || $0.commonKey == .commonKeyTitle
        } ?? groups.first?.items.first
        guard let item else { return }
        Task { @MainActor in
            let v = try? await item.load(.stringValue)
            let clean = v?.trimmingCharacters(in: .whitespacesAndNewlines)
            self.trackTitle = (clean?.isEmpty ?? true) || clean == "-" ? nil : clean
            debugLog("meta \(self.trackTitle ?? "-")")
            self.publishNowPlaying()
        }
    }

    // MARK: YouTube lists

    func refreshLists(force: Bool = false) {
        guard YT.path != nil, !refreshing else { return }
        if !force, let l = lastRefresh, Date().timeIntervalSince(l) < 12 * 3600 { return }
        if force, let l = lastRefresh, Date().timeIntervalSince(l) < 600 { return }
        refreshing = true
        Task {
            let c = await YT.refreshLists()
            self.refreshing = false
            self.lastRefresh = Date()
            if let c { self.genres = Catalog.build(with: c) }
        }
    }

    // MARK: System integration

    private func persist() {
        let d = UserDefaults.standard
        d.set(genreID, forKey: "genre")
        d.set(current?.id, forKey: "station")
    }

    private func publishNowPlaying() {
        let center = MPNowPlayingInfoCenter.default()
        guard let c = current else { center.nowPlayingInfo = nil; return }
        center.nowPlayingInfo = [
            MPMediaItemPropertyTitle: trackTitle ?? c.name,
            MPMediaItemPropertyArtist: trackTitle == nil ? c.detail : c.name,
            MPMediaItemPropertyAlbumTitle: genre.name,
            MPNowPlayingInfoPropertyIsLiveStream: c.isLive,
        ]
        center.playbackState = isPlaying ? .playing : .paused
    }

    private func setupRemoteCommands() {
        let rc = MPRemoteCommandCenter.shared()
        rc.togglePlayPauseCommand.addTarget { [weak self] _ in self?.toggle(); return .success }
        rc.playCommand.addTarget { [weak self] _ in self?.resume(); return .success }
        rc.pauseCommand.addTarget { [weak self] _ in self?.pause(); return .success }
        rc.nextTrackCommand.addTarget { [weak self] _ in self?.next(); return .success }
        rc.previousTrackCommand.addTarget { [weak self] _ in self?.previous(); return .success }
    }

    var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            objectWillChange.send()
            try? newValue ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
        }
    }
}

private let debugOn = ProcessInfo.processInfo.environment["HUM_PLAY"] != nil
func debugLog(_ s: @autoclosure () -> String) {
    guard debugOn else { return }
    FileHandle.standardError.write(Data((s() + "\n").utf8))
}
