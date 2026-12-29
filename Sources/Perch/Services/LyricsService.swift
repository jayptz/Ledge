import Combine
import Foundation

struct LyricLine: Equatable, Sendable {
    var time: TimeInterval
    var text: String
}

struct LyricDisplay: Equatable, Sendable {
    var current: String
    var next: String?
}

final class LyricsService: ObservableObject {
    @Published private(set) var lines: [LyricLine] = []
    @Published private(set) var isVisible = false

    private var cache: [String: [LyricLine]] = [:]
    private var currentKey: String?
    private var task: Task<Void, Never>?
    private var isMonitoring = false

    func setMonitoring(_ monitoring: Bool) {
        dispatchPrecondition(condition: .onQueue(.main))
        isMonitoring = monitoring
        if !monitoring {
            task?.cancel()
            task = nil
        }
    }

    func follow(_ track: NowPlaying?) {
        dispatchPrecondition(condition: .onQueue(.main))
        guard isMonitoring else { return }
        guard let track, !track.title.isEmpty, !track.artist.isEmpty else {
            clear()
            return
        }
        let key = track.trackKey
        guard key != currentKey else { return }
        currentKey = key

        if let cached = cache[key] {
            apply(cached)
            return
        }

        task?.cancel()
        task = Task { [weak self] in
            let fetched = await LyricsClient.fetch(
                artist: track.artist,
                title: track.title,
                album: track.album,
                duration: track.duration
            )
            await MainActor.run { [weak self] in
                guard let self, self.isMonitoring, self.currentKey == key, !Task.isCancelled else { return }
                self.cache[key] = fetched
                self.apply(fetched)
            }
        }
    }

    func display(at position: TimeInterval) -> LyricDisplay? {
        guard isVisible, !lines.isEmpty else { return nil }
        var currentIndex = 0
        for (index, line) in lines.enumerated() {
            if line.time <= position {
                currentIndex = index
            } else {
                break
            }
        }
        let current = lines[currentIndex].text
        let next = currentIndex + 1 < lines.count ? lines[currentIndex + 1].text : nil
        if current.isEmpty, next == nil { return nil }
        return LyricDisplay(current: current, next: next)
    }

    private func apply(_ lines: [LyricLine]) {
        self.lines = lines
        isVisible = !lines.isEmpty
    }

    private func clear() {
        task?.cancel()
        task = nil
        currentKey = nil
        lines = []
        isVisible = false
    }
}

private enum LyricsClient {
    static func fetch(artist: String, title: String, album: String, duration: TimeInterval) async -> [LyricLine] {
        if let record = await get(artist: artist, title: title, album: album, duration: duration),
           let lines = parse(record) {
            return lines
        }
        if let record = await search(artist: artist, title: title, duration: duration),
           let lines = parse(record) {
            return lines
        }
        return []
    }

    private static func get(artist: String, title: String, album: String, duration: TimeInterval) async -> LyricsRecord? {
        var items = [
            URLQueryItem(name: "artist_name", value: artist),
            URLQueryItem(name: "track_name", value: title)
        ]
        if !album.isEmpty {
            items.append(URLQueryItem(name: "album_name", value: album))
        }
        let seconds = Int(duration.rounded())
        if seconds >= 1 && seconds <= 3600 {
            items.append(URLQueryItem(name: "duration", value: String(seconds)))
        }
        return await request(path: "/api/get", items: items, as: LyricsRecord.self)
    }

    private static func search(artist: String, title: String, duration: TimeInterval) async -> LyricsRecord? {
        let items = [
            URLQueryItem(name: "track_name", value: title),
            URLQueryItem(name: "artist_name", value: artist)
        ]
        guard let records = await request(path: "/api/search", items: items, as: [LyricsRecord].self) else {
            return nil
        }
        let seconds = duration.rounded()
        let synced = records.filter { !($0.syncedLyrics ?? "").isEmpty }
        if seconds >= 1, let close = synced.first(where: { abs(($0.duration ?? 0) - seconds) <= 2 }) {
            return close
        }
        return synced.first ?? records.first
    }

    private static func parse(_ record: LyricsRecord) -> [LyricLine]? {
        if record.instrumental == true { return [] }
        guard let synced = record.syncedLyrics, !synced.isEmpty else { return nil }
        let lines = LRCParser.parse(synced)
        return lines.isEmpty ? nil : lines
    }

    private static func request<T: Decodable>(path: String, items: [URLQueryItem], as type: T.Type) async -> T? {
        var components = URLComponents(string: "https://lrclib.net\(path)")
        components?.queryItems = items
        guard let url = components?.url else { return nil }
        var request = URLRequest(url: url)
        request.setValue("Perch/0.1 (https://github.com/jayptz/Ledge)", forHTTPHeaderField: "User-Agent")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { return nil }
            if http.statusCode == 404 { return nil }
            guard (200..<300).contains(http.statusCode) else { return nil }
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            return nil
        }
    }
}

private struct LyricsRecord: Decodable {
    var duration: Double?
    var instrumental: Bool?
    var syncedLyrics: String?
}

enum LRCParser {
    static func parse(_ text: String) -> [LyricLine] {
        let pattern = #"\[(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?\]"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        var lines: [LyricLine] = []

        for raw in text.components(separatedBy: .newlines) {
            let ns = raw as NSString
            let matches = regex.matches(in: raw, range: NSRange(location: 0, length: ns.length))
            guard !matches.isEmpty else { continue }
            let last = matches[matches.count - 1]
            let lyric = ns.substring(from: last.range.location + last.range.length)
                .trimmingCharacters(in: .whitespaces)
            for match in matches {
                guard let time = timestamp(in: ns, match: match) else { continue }
                lines.append(LyricLine(time: time, text: lyric))
            }
        }

        return lines.sorted { $0.time < $1.time }
    }

    private static func timestamp(in text: NSString, match: NSTextCheckingResult) -> TimeInterval? {
        guard match.numberOfRanges >= 3 else { return nil }
        let minutes = Double(text.substring(with: match.range(at: 1))) ?? 0
        let seconds = Double(text.substring(with: match.range(at: 2))) ?? 0
        var fraction = 0.0
        if match.numberOfRanges >= 4, match.range(at: 3).location != NSNotFound {
            let raw = text.substring(with: match.range(at: 3))
            if let value = Double(raw) {
                fraction = value / pow(10, Double(raw.count))
            }
        }
        return minutes * 60 + seconds + fraction
    }
}
