import AppKit
import ImageIO
import SwiftUI

struct Artwork: Equatable {
    let key: String
    let image: NSImage
    let tint: NSColor      // dominant hue from the image
    let aspect: CGFloat    // width / height

    static func == (a: Artwork, b: Artwork) -> Bool { a.key == b.key }
}

/// Finds and loads cover art for whatever is playing, and pulls its main colour.
/// Only works while a viewer is open (`demand > 0`); otherwise it holds nothing.
@MainActor
final class ArtStore: ObservableObject {
    @Published private(set) var art: Artwork?

    private var cache: [String: Artwork] = [:]
    private var order: [String] = []
    private var task: Task<Void, Never>?
    private var wantKey = ""
    private var last: (Station?, String?) = (nil, nil)

    private static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.urlCache = nil
        c.timeoutIntervalForRequest = 10
        return URLSession(configuration: c)
    }()

    var demand = 0 {
        didSet {
            if demand > 0, oldValue == 0 { update(last.0, track: last.1, force: true) }
            if demand == 0 { task?.cancel(); art = nil; cache.removeAll(); order.removeAll(); wantKey = "" }
        }
    }

    func update(_ station: Station?, track: String?, force: Bool = false) {
        last = (station, track)
        guard demand > 0, let s = station else { return }
        let key = s.id + "|" + (s.isLive && !s.id.hasPrefix("yt:") ? (track ?? "") : "")
        if key == wantKey, !force { return }
        wantKey = key
        if let hit = cache[key] { art = hit; return }
        task?.cancel()
        task = Task {
            let result = await Self.load(s, track: track, key: key)
            guard !Task.isCancelled, key == self.wantKey else { return }
            if let result { self.remember(result) }
            self.art = result
        }
    }

    private func remember(_ a: Artwork) {
        cache[a.key] = a
        order.append(a.key)
        if order.count > 6 { cache[order.removeFirst()] = nil }
    }

    // MARK: Lookup

    private static func load(_ s: Station, track: String?, key: String) async -> Artwork? {
        for url in await candidates(s, track: track) {
            if Task.isCancelled { return nil }
            if let a = await fetch(url, key: key) { return a }
        }
        return nil
    }

    private static func candidates(_ s: Station, track: String?) async -> [URL] {
        switch s.source {
        case .youtube(let id, _):
            return ["maxresdefault", "hqdefault"].compactMap { URL(string: "https://i.ytimg.com/vi/\(id)/\($0).jpg") }
        case .stream(let url):
            var list: [URL] = []
            if let t = track, let cover = await itunesCover(for: t) { list.append(cover) }
            if url.host?.contains("somafm.com") == true,
               let ch = url.lastPathComponent.components(separatedBy: "-").first,
               let logo = URL(string: "https://api.somafm.com/logos/512/\(ch)512.png") {
                list.append(logo)
            }
            return list
        }
    }

    /// "Artist - Title" -> 600px album cover from the iTunes Search API (free, no key).
    private static func itunesCover(for track: String) async -> URL? {
        let cleaned = track.replacingOccurrences(of: #"\s*[\(\[].*?[\)\]]"#, with: "", options: .regularExpression)
        let parts = cleaned.components(separatedBy: " - ")
        guard parts.count >= 2 else { return nil }
        let artist = parts[0].trimmingCharacters(in: .whitespaces)
        var c = URLComponents(string: "https://itunes.apple.com/search")!
        c.queryItems = [.init(name: "term", value: cleaned.replacingOccurrences(of: " - ", with: " ")),
                        .init(name: "entity", value: "song"), .init(name: "limit", value: "3")]
        guard let u = c.url, let (data, _) = try? await session.data(from: u),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = json["results"] as? [[String: Any]] else { return nil }
        // Only accept a match whose artist overlaps the stream's artist, to avoid wrong covers.
        func words(_ x: String) -> Set<String> {
            Set(x.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init))
        }
        let want = words(artist).filter { $0.count > 2 }
        for r in results {
            guard let name = r["artistName"] as? String, let art = r["artworkUrl100"] as? String else { continue }
            let got = words(name)
            if want.isEmpty || !want.isDisjoint(with: got) {
                return URL(string: art.replacingOccurrences(of: "100x100bb", with: "600x600bb"))
            }
        }
        return nil
    }

    private static func fetch(_ url: URL, key: String) async -> Artwork? {
        guard let (data, resp) = try? await session.data(from: url),
              (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return await Task.detached(priority: .utility) { () -> Artwork? in
            // Decode straight to a bounded size so a big cover can't balloon memory.
            guard let src = CGImageSourceCreateWithData(data as CFData, nil),
                  let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, [
                      kCGImageSourceCreateThumbnailFromImageAlways: true,
                      kCGImageSourceCreateThumbnailWithTransform: true,
                      kCGImageSourceThumbnailMaxPixelSize: 900,
                      kCGImageSourceShouldCacheImmediately: true,
                  ] as CFDictionary),
                  cg.width > 150 else { return nil }
            let img = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
            return Artwork(key: key, image: img, tint: dominantColor(cg),
                           aspect: CGFloat(cg.width) / CGFloat(cg.height))
        }.value
    }

    /// Most common saturated hue, weighted by saturation x brightness, from a 24x24 sample.
    nonisolated static func dominantColor(_ cg: CGImage) -> NSColor {
        let n = 24
        var px = [UInt8](repeating: 0, count: n * n * 4)
        let ok = px.withUnsafeMutableBytes { buf -> Bool in
            guard let ctx = CGContext(data: buf.baseAddress, width: n, height: n, bitsPerComponent: 8,
                                      bytesPerRow: n * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.interpolationQuality = .medium
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: n, height: n))
            return true
        }
        guard ok else { return .darkGray }
        var bw = [CGFloat](repeating: 0, count: 12), br = bw, bg = bw, bb = bw
        var ar: CGFloat = 0, ag: CGFloat = 0, ab: CGFloat = 0
        for i in stride(from: 0, to: px.count, by: 4) {
            let r = CGFloat(px[i]) / 255, g = CGFloat(px[i + 1]) / 255, b = CGFloat(px[i + 2]) / 255
            ar += r; ag += g; ab += b
            let mx = max(r, g, b), mn = min(r, g, b)
            let v = mx, s = mx == 0 ? 0 : (mx - mn) / mx
            guard s > 0.2, v > 0.2 else { continue }
            var h: CGFloat
            if mx == r { h = (g - b) / (mx - mn) } else if mx == g { h = 2 + (b - r) / (mx - mn) } else { h = 4 + (r - g) / (mx - mn) }
            h = (h / 6).truncatingRemainder(dividingBy: 1); if h < 0 { h += 1 }
            let k = min(11, Int(h * 12)), w = s * v
            bw[k] += w; br[k] += r * w; bg[k] += g * w; bb[k] += b * w
        }
        if let k = bw.indices.max(by: { bw[$0] < bw[$1] }), bw[k] > 3 {
            return NSColor(srgbRed: br[k] / bw[k], green: bg[k] / bw[k], blue: bb[k] / bw[k], alpha: 1)
        }
        let c = CGFloat(n * n)
        return NSColor(srgbRed: ar / c, green: ag / c, blue: ab / c, alpha: 1)
    }
}

/// Background tones derived from the art colour, Spotify style: a rich mid tone fading to near black.
struct ArtPalette {
    let top: Color
    let bottom: Color

    init(_ tint: NSColor?) {
        let c = (tint ?? NSColor(srgbRed: 0.35, green: 0.30, blue: 0.28, alpha: 1)).usingColorSpace(.sRGB) ?? .darkGray
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        let sat = min(s, 0.72)
        top = Color(hue: h, saturation: sat, brightness: 0.44)
        bottom = Color(hue: h, saturation: min(sat + 0.1, 0.85), brightness: 0.10)
    }
}
