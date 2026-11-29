import Foundation

struct YTEntry: Codable { let id: String; let title: String; let tag: String? }
struct YTCache: Codable { var fetched: Date; var lofi: [YTEntry]; var ncs: [YTEntry] }

/// Thin wrapper over yt-dlp. It is only launched to list channels (twice a day at most)
/// and to turn a video id into a direct audio URL. The process exits right after.
enum YT {
    static let path: String? = [
        "/opt/homebrew/bin/yt-dlp", "/usr/local/bin/yt-dlp", NSHomeDirectory() + "/.local/bin/yt-dlp",
    ].first { FileManager.default.isExecutableFile(atPath: $0) }

    private static let cacheURL: URL = {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("site.aviroop.hum", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("youtube.json")
    }()

    static func loadCache() -> YTCache? {
        guard let d = try? Data(contentsOf: cacheURL) else { return nil }
        return try? JSONDecoder().decode(YTCache.self, from: d)
    }

    static func run(_ args: [String], timeout: TimeInterval = 45) async -> String? {
        guard let path else { return nil }
        return await withCheckedContinuation { cont in
            DispatchQueue.global(qos: .utility).async {
                let p = Process()
                p.executableURL = URL(fileURLWithPath: path)
                p.arguments = ["-q", "--no-warnings"] + args
                p.qualityOfService = .utility
                var env = ProcessInfo.processInfo.environment
                env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
                p.environment = env
                let out = Pipe()
                p.standardOutput = out
                p.standardError = FileHandle.nullDevice
                do { try p.run() } catch { cont.resume(returning: nil); return }
                let kill = DispatchWorkItem { if p.isRunning { p.terminate() } }
                DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: kill)
                let data = out.fileHandleForReading.readDataToEndOfFile()
                p.waitUntilExit()
                kill.cancel()
                cont.resume(returning: p.terminationStatus == 0 ? String(decoding: data, as: UTF8.self) : nil)
            }
        }
    }

    /// Direct audio URL plus its expiry. Live = audio-only HLS, track = m4a.
    static func resolve(id: String, live: Bool) async -> (URL, Date)? {
        let format = live ? "234/233/bestaudio" : "140/bestaudio[ext=m4a]/bestaudio"
        guard let out = await run(["--no-playlist", "-f", format, "-g", "https://www.youtube.com/watch?v=\(id)"], timeout: 30),
              let line = out.split(separator: "\n").first, let url = URL(string: String(line)) else { return nil }
        var expiry = Date().addingTimeInterval(4 * 3600)
        if let r = line.range(of: #"expire[/=](\d+)"#, options: .regularExpression) {
            let digits = line[r].drop { !$0.isNumber }
            if let t = TimeInterval(digits) { expiry = Date(timeIntervalSince1970: t) }
        }
        return (url, expiry)
    }

    /// Re-list Lofi Girl live radios and recent NCS releases.
    static func refreshLists() async -> YTCache? {
        async let lofiOut = run(["--flat-playlist", "--playlist-end", "25",
                                 "--print", "%(id)s\t%(live_status)s\t%(title)s",
                                 "https://www.youtube.com/@LofiGirl/streams"])
        async let ncsOut = run(["--flat-playlist", "--playlist-end", "200",
                                "--print", "%(id)s\t%(duration)s\t%(title)s",
                                "https://www.youtube.com/@NoCopyrightSounds/videos"], timeout: 90)
        let (l, n) = await (lofiOut, ncsOut)
        if l == nil && n == nil { return nil }
        let old = loadCache()

        let lofi: [YTEntry] = l.map { out in
            out.split(separator: "\n").compactMap { row in
                let f = row.split(separator: "\t", maxSplits: 2).map(String.init)
                guard f.count == 3, f[1] == "is_live" else { return nil }
                return YTEntry(id: f[0], title: f[2], tag: nil)
            }
        } ?? old?.lofi ?? []

        // "Artist - Title | Genre | NCS - Copyright Free Music", skip shorts and long mixes.
        let ncs: [YTEntry] = n.map { out in
            out.split(separator: "\n").compactMap { row in
                let f = row.split(separator: "\t", maxSplits: 2).map(String.init)
                guard f.count == 3, let dur = Double(f[1]), dur >= 75, dur <= 600 else { return nil }
                let parts = f[2].components(separatedBy: " | ")
                guard parts.count >= 3, parts.last?.contains("NCS") == true else { return nil }
                return YTEntry(id: f[0], title: parts[0], tag: parts[1])
            }
        } ?? old?.ncs ?? []

        let cache = YTCache(fetched: Date(), lofi: lofi, ncs: ncs)
        if let d = try? JSONEncoder().encode(cache) { try? d.write(to: cacheURL, options: .atomic) }
        return cache
    }
}
