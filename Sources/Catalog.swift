import Foundation
import SwiftUI

enum Source: Hashable {
    case stream(URL)
    case youtube(id: String, live: Bool)
}

struct Station: Identifiable, Hashable {
    let id: String
    let name: String
    let detail: String
    let source: Source

    var isLive: Bool {
        if case .youtube(_, let live) = source { return live }
        return true
    }
}

struct Genre: Identifiable {
    let id: String
    let name: String
    let symbol: String
    let tint: Color
    var stations: [Station]
}

// MARK: - Built-in radio streams (no extra tools needed)

private func radio(_ name: String, _ url: String, _ detail: String = "SomaFM") -> Station {
    Station(id: url, name: name, detail: detail, source: .stream(URL(string: url)!))
}

/// Highest quality SomaFM offers: 256k MP3 where available, otherwise 128k AAC (better than 128k MP3).
private let soma256: Set<String> = ["groovesalad", "synphaera", "dubstep", "dronezone"]
private func soma(_ name: String, _ channel: String) -> Station {
    let fmt = soma256.contains(channel) ? "256-mp3" : "128-aac"
    return radio(name, "https://ice4.somafm.com/\(channel)-\(fmt)")
}

enum Catalog {
    static func base() -> [Genre] {
        [
            Genre(id: "focus", name: "Deep Focus", symbol: "brain.head.profile",
                  tint: Color(red: 0.42, green: 0.47, blue: 0.86), stations: [
                    soma("Groove Salad", "groovesalad"),
                    soma("Deep Space One", "deepspaceone"),
                    soma("Synphaera", "synphaera"),
                    soma("Space Station Soma", "spacestation"),
                    soma("Mission Control", "missioncontrol"),
                  ]),
            Genre(id: "lofi", name: "Lofi Beats", symbol: "headphones",
                  tint: Color(red: 0.86, green: 0.58, blue: 0.34), stations: [
                    soma("Fluid", "fluid"),
                    radio("I Love Chillhop", "https://ilm.stream12.radiohost.de/ilm_ilovechillhop_mp3-192", "ilovemusic"),
                    radio("Chillhop Coding Radio", "https://stream.emergent.fm/chillhop", "Emergent FM"),
                    radio("Chillofi", "https://azc.rdstream-5677.dez.ovh/listen/chillofi/radio.mp3", "Chillofi"),
                  ]),
            Genre(id: "house", name: "House Beats", symbol: "house.fill",
                  tint: Color(red: 0.24, green: 0.64, blue: 0.60), stations: [
                    soma("Beat Blender", "beatblender"),
                    radio("Deep House", "http://strm112.1.fm/deephouse_mobile_mp3", "1.FM"),
                    radio("Deep Tech & House", "http://strm112.1.fm/deeptech_mobile_mp3", "1.FM"),
                    radio("Deep House Radio", "http://live.dancemusic.ro:7000/radio.mp3", "Bucharest"),
                  ]),
            Genre(id: "dance", name: "Dance Beats", symbol: "figure.dance",
                  tint: Color(red: 0.90, green: 0.42, blue: 0.46), stations: [
                    radio("Intense Radio", "https://secure.live-streams.nl/main", "We love Dance"),
                    radio("Ibiza Global Radio", "http://ibizaglobalradio.streaming-pro.com:8024/", "Ibiza"),
                    radio("Techno", "http://stream.sunshine-live.de/techno/mp3-192/stream.sunshine-live.de/", "Sunshine Live"),
                    soma("The Trip", "thetrip"),
                    radio("After Hours", "https://r.bgp.rodeo/listen/after_hours/radio.mp3", "Melodic house"),
                  ]),
            Genre(id: "bass", name: "Bass & DnB", symbol: "waveform.path",
                  tint: Color(red: 0.60, green: 0.42, blue: 0.86), stations: [
                    radio("Bassdrive", "http://stream.bassdrive.uk:8200/", "Drum & bass"),
                    radio("UK Bass Radio", "https://s2.ssl-stream.com/listen/uk_bass_radio/stream", "UK bass"),
                    soma("Dub Step Beyond", "dubstep"),
                  ]),
            Genre(id: "synth", name: "Synthwave", symbol: "sun.horizon.fill",
                  tint: Color(red: 0.84, green: 0.36, blue: 0.68), stations: [
                    radio("Nightride FM", "https://stream.nightride.fm/nightride.mp3", "Nightride"),
                    radio("Chillsynth FM", "https://stream.nightride.fm/chillsynth.mp3", "Nightride"),
                    radio("Datawave FM", "https://stream.nightride.fm/datawave.mp3", "Nightride"),
                    radio("Nightwave Plaza", "https://radio.plaza.one/mp3", "Vaporwave"),
                    soma("Vaporwaves", "vaporwaves"),
                  ]),
            Genre(id: "chill", name: "Chill Lounge", symbol: "cup.and.saucer.fill",
                  tint: Color(red: 0.50, green: 0.64, blue: 0.44), stations: [
                    soma("Lush", "lush"),
                    soma("Secret Agent", "secretagent"),
                    soma("Groove Salad Classic", "gsclassic"),
                    soma("Illinois Street Lounge", "illstreet"),
                  ]),
            Genre(id: "sleep", name: "Sleep", symbol: "moon.zzz.fill",
                  tint: Color(red: 0.40, green: 0.50, blue: 0.70), stations: [
                    soma("Drone Zone", "dronezone"),
                    soma("Drone Zone 2", "dz2"),
                  ]),
        ]
    }

    /// Merge the YouTube lists (Lofi Girl live radios, NCS tracks) into the base genres.
    static func build(with yt: YTCache?) -> [Genre] {
        var genres = base()
        guard let yt, YT.path != nil else { return genres }

        var front: [String: [Station]] = [:], tail: [String: [Station]] = [:]
        func add(_ s: Station, to id: String, front first: Bool) {
            if first { front[id, default: []].append(s) } else { tail[id, default: []].append(s) }
        }

        for e in yt.lofi {
            let t = e.title.lowercased()
            if t.contains("study with me") || t.contains("pomodoro") { continue }
            let (name, sub) = splitLofiTitle(e.title)
            let s = Station(id: "yt:" + e.id, name: name, detail: "Lofi Girl · " + sub,
                            source: .youtube(id: e.id, live: true))
            switch true {
            case t.contains("synth ambient"), t.contains("piano"), t.contains("classical"):
                add(s, to: "focus", front: false)
            case t.contains("lofi house"): add(s, to: "house", front: false)
            case t.contains("synthwave"): add(s, to: "synth", front: false)
            case t.contains("sleep"): add(s, to: "sleep", front: true)
            case t.contains("relaxing jazz"): add(s, to: "chill", front: false)
            case t.contains("christmas"), t.contains("halloween"), t.contains("summer"):
                add(s, to: "lofi", front: false)
            default: add(s, to: "lofi", front: true)
            }
        }
        for i in genres.indices {
            let id = genres[i].id
            genres[i].stations = (front[id] ?? []) + genres[i].stations + (tail[id] ?? [])
        }

        if !yt.ncs.isEmpty {
            var rng = SeededRNG(seed: UInt64(yt.fetched.timeIntervalSince1970))
            let tracks = yt.ncs.shuffled(using: &rng).map { e -> Station in
                Station(id: "yt:" + e.id, name: e.title, detail: "NCS · " + (e.tag ?? "Track"),
                        source: .youtube(id: e.id, live: false))
            }
            genres.append(Genre(id: "ncs", name: "NCS", symbol: "bolt.fill",
                                tint: Color(red: 0.93, green: 0.70, blue: 0.22), stations: tracks))
        }
        return genres
    }

    /// "lofi hip hop radio 📚 beats to relax/study to" -> ("Lofi Hip Hop Radio", "beats to relax/study to")
    static func splitLofiTitle(_ title: String) -> (String, String) {
        var head = "", tail = "", hitEmoji = false
        for ch in title {
            let emoji = ch.unicodeScalars.contains { $0.properties.isEmojiPresentation || ($0.properties.isEmoji && $0.value > 0x2000) }
            if emoji { hitEmoji = true; continue }
            if hitEmoji { tail.append(ch) } else { head.append(ch) }
        }
        let name = head.trimmingCharacters(in: .whitespaces).capitalized
            .replacingOccurrences(of: "24/7 ", with: "")
        let sub = tail.trimmingCharacters(in: CharacterSet.whitespaces.union(.punctuationCharacters))
        return (name.isEmpty ? title : name, sub.isEmpty ? "live" : sub)
    }
}

/// Small deterministic RNG so the NCS shuffle stays stable between launches.
struct SeededRNG: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
