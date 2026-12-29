import AppKit
import Combine
import Foundation

enum MusicApp: String, Equatable, Sendable {
    case spotify
    case appleMusic

    var bundleIdentifier: String {
        switch self {
        case .spotify: return "com.spotify.client"
        case .appleMusic: return "com.apple.Music"
        }
    }

    var scriptName: String {
        switch self {
        case .spotify: return "Spotify"
        case .appleMusic: return "Music"
        }
    }
}

struct NowPlaying: Equatable {
    var app: MusicApp
    var title: String
    var artist: String
    var album: String
    var duration: TimeInterval
    var position: TimeInterval
    var isPlaying: Bool
    var artwork: NSImage?

    var trackKey: String {
        "\(app.rawValue)|\(artist)|\(title)|\(album)|\(Int(duration.rounded()))"
    }

    static func == (lhs: NowPlaying, rhs: NowPlaying) -> Bool {
        lhs.app == rhs.app
            && lhs.title == rhs.title
            && lhs.artist == rhs.artist
            && lhs.album == rhs.album
            && lhs.duration == rhs.duration
            && lhs.position == rhs.position
            && lhs.isPlaying == rhs.isPlaying
            && lhs.artwork === rhs.artwork
    }
}

final class MusicService: ObservableObject {
    @Published private(set) var nowPlaying: NowPlaying?

    private var isMonitoring = false
    private var timer: Timer?
    private var lastApp: MusicApp?
    private var artworkKey: String?
    private let scriptQueue = DispatchQueue(label: "perch.applescript", qos: .userInitiated)

    func setMonitoring(_ monitoring: Bool) {
        dispatchPrecondition(condition: .onQueue(.main))
        guard monitoring != isMonitoring else { return }
        isMonitoring = monitoring
        if monitoring {
            refresh()
            let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
                self?.refresh()
            }
            timer.tolerance = 0.15
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        } else {
            timer?.invalidate()
            timer = nil
        }
    }

    func playPause() {
        sendCommand("playpause")
    }

    func nextTrack() {
        sendCommand("next track")
    }

    func previousTrack() {
        sendCommand("previous track")
    }

    private func sendCommand(_ command: String) {
        dispatchPrecondition(condition: .onQueue(.main))
        guard let app = nowPlaying?.app ?? lastApp, isRunning(app) else { return }
        let source = "tell application \"\(app.scriptName)\" to \(command)"
        scriptQueue.async { [weak self] in
            _ = AppleScriptRunner.run(source)
            DispatchQueue.main.async {
                self?.refresh()
            }
        }
    }

    private func refresh() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard isMonitoring else { return }
        let spotifyRunning = isRunning(.spotify)
        let musicRunning = isRunning(.appleMusic)
        guard spotifyRunning || musicRunning else {
            if nowPlaying != nil { nowPlaying = nil }
            return
        }

        scriptQueue.async { [weak self] in
            let spotify = spotifyRunning ? MusicReader.read(.spotify) : nil
            let music = musicRunning ? MusicReader.read(.appleMusic) : nil
            DispatchQueue.main.async {
                guard let self, self.isMonitoring else { return }
                self.apply(spotify: spotify, music: music)
            }
        }
    }

    private func apply(spotify: MusicReader.Track?, music: MusicReader.Track?) {
        let chosen = pick(spotify: spotify, music: music)
        guard let chosen else {
            if nowPlaying != nil { nowPlaying = nil }
            artworkKey = nil
            return
        }

        lastApp = chosen.app
        let next = NowPlaying(
            app: chosen.app,
            title: chosen.title,
            artist: chosen.artist,
            album: chosen.album,
            duration: chosen.duration,
            position: chosen.position,
            isPlaying: chosen.isPlaying,
            artwork: nowPlaying?.trackKey == chosen.trackKey ? nowPlaying?.artwork : nil
        )
        if next != nowPlaying {
            nowPlaying = next
        }
        loadArtworkIfNeeded(for: next, artworkURL: chosen.artworkURL)
    }

    private func pick(spotify: MusicReader.Track?, music: MusicReader.Track?) -> MusicReader.Track? {
        let playing = [spotify, music].compactMap { $0 }.filter(\.isPlaying)
        if let lastApp, let match = playing.first(where: { $0.app == lastApp }) {
            return match
        }
        if let first = playing.first { return first }

        let paused = [spotify, music].compactMap { $0 }
        if let lastApp, let match = paused.first(where: { $0.app == lastApp }) {
            return match
        }
        return paused.first
    }

    private func loadArtworkIfNeeded(for track: NowPlaying, artworkURL: URL?) {
        guard artworkKey != track.trackKey else { return }
        artworkKey = track.trackKey

        if track.app == .spotify, let artworkURL {
            Task.detached(priority: .utility) { [weak self] in
                let image = await ArtworkLoader.image(from: artworkURL)
                await MainActor.run { [weak self] in
                    self?.applyArtwork(image, for: track.trackKey)
                }
            }
            return
        }

        if track.app == .appleMusic {
            scriptQueue.async { [weak self] in
                let image = MusicReader.appleMusicArtwork()
                DispatchQueue.main.async {
                    self?.applyArtwork(image, for: track.trackKey)
                }
            }
        }
    }

    private func applyArtwork(_ image: NSImage?, for key: String) {
        guard var current = nowPlaying, current.trackKey == key else { return }
        current.artwork = image
        nowPlaying = current
    }

    private func isRunning(_ app: MusicApp) -> Bool {
        NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == app.bundleIdentifier }
    }
}

private enum MusicReader {
    struct Track {
        var app: MusicApp
        var title: String
        var artist: String
        var album: String
        var duration: TimeInterval
        var position: TimeInterval
        var isPlaying: Bool
        var artworkURL: URL?

        var trackKey: String {
            "\(app.rawValue)|\(artist)|\(title)|\(album)|\(Int(duration.rounded()))"
        }
    }

    static func read(_ app: MusicApp) -> Track? {
        let durationExpr = app == .spotify ? "((duration of t) / 1000)" : "(duration of t)"
        let artworkExpr = app == .spotify ? "(artwork url of t as string)" : "\"\""
        let source = """
        tell application "\(app.scriptName)"
            if player state is stopped then
                return {"stopped", "", "", "", 0, 0, ""}
            end if
            set t to current track
            return {(player state as string), (name of t as string), (artist of t as string), (album of t as string), \(durationExpr), player position, \(artworkExpr)}
        end tell
        """
        guard let result = AppleScriptRunner.run(source), result.numberOfItems >= 7 else { return nil }
        let state = result.atIndex(1)?.stringValue ?? ""
        if state == "stopped" || state.isEmpty { return nil }
        let title = result.atIndex(2)?.stringValue ?? ""
        guard !title.isEmpty else { return nil }
        let artworkText = result.atIndex(7)?.stringValue ?? ""
        return Track(
            app: app,
            title: title,
            artist: result.atIndex(3)?.stringValue ?? "",
            album: result.atIndex(4)?.stringValue ?? "",
            duration: result.atIndex(5)?.doubleValue ?? 0,
            position: result.atIndex(6)?.doubleValue ?? 0,
            isPlaying: state == "playing",
            artworkURL: URL(string: artworkText)
        )
    }

    static func appleMusicArtwork() -> NSImage? {
        let source = """
        tell application "Music"
            try
                if (count of artworks of current track) is 0 then return ""
                try
                    return raw data of artwork 1 of current track
                on error
                    return data of artwork 1 of current track
                end try
            on error
                return ""
            end try
        end tell
        """
        guard let result = AppleScriptRunner.run(source) else { return nil }
        let data = result.data
        guard !data.isEmpty else { return nil }
        return NSImage(data: data)
    }
}

private enum ArtworkLoader {
    static func image(from url: URL) async -> NSImage? {
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return nil
            }
            return NSImage(data: data)
        } catch {
            return nil
        }
    }
}

private enum AppleScriptRunner {
    static func run(_ source: String) -> NSAppleEventDescriptor? {
        var error: NSDictionary?
        guard let script = NSAppleScript(source: source) else { return nil }
        let result = script.executeAndReturnError(&error)
        if error != nil { return nil }
        return result
    }
}
