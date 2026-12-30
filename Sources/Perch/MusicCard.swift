import AppKit
import SwiftUI

struct MusicCard: View {
    @ObservedObject var service: MusicService
    @ObservedObject var lyrics: LyricsService
    var artworkNamespace: Namespace.ID

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var playBounce = 0
    @State private var skipBounce = 0

    var body: some View {
        WidgetChrome(title: "Music", accessibilityLabel: accessibilityText) {
            if let track = service.nowPlaying {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .center, spacing: 10) {
                        artwork(track.artwork, isPlaying: track.isPlaying)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.title)
                                .font(.headline)
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Text(track.artist)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 8)
                        controls(isPlaying: track.isPlaying)
                    }

                    ProgressView(value: clampedPosition(track), total: max(track.duration, 1))
                        .progressViewStyle(.linear)
                        .tint(.accentColor)
                        .animation(PerchMotion.animation(reduceMotion: reduceMotion), value: track.position)

                    HStack {
                        Text(clock(track.position))
                        Spacer()
                        Text(clock(track.duration))
                    }
                    .font(.caption2)
                    .perchNumeric()
                    .foregroundStyle(.secondary)

                    if let display = lyrics.display(at: track.position) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(display.current)
                                .font(.caption)
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            if let next = display.next, !next.isEmpty {
                                Text(next)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
            } else {
                Text("Not playing")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        }
    }

    private var accessibilityText: String {
        if let track = service.nowPlaying {
            let state = track.isPlaying ? "playing" : "paused"
            return "Music, \(track.title) by \(track.artist), \(state)"
        }
        return "Music, not playing"
    }

    private func artwork(_ image: NSImage?, isPlaying: Bool) -> some View {
        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                Image(systemName: "music.note")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .symbolEffect(.variableColor.iterative, isActive: isPlaying && !reduceMotion)
            }
        }
        .frame(width: 48, height: 48)
        .background(.quaternary)
        .perchInnerClip()
        .matchedGeometryEffect(id: "music.artwork", in: artworkNamespace)
    }

    private func controls(isPlaying: Bool) -> some View {
        HStack(spacing: 8) {
            Button {
                skipBounce += 1
                service.previousTrack()
            } label: {
                Image(systemName: "backward.fill")
                    .symbolEffect(.bounce, value: reduceMotion ? 0 : skipBounce)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Previous track")

            Button {
                playBounce += 1
                service.playPause()
            } label: {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .symbolEffect(.bounce, value: reduceMotion ? 0 : playBounce)
            }
            .perchGlassButton()
            .accessibilityLabel(isPlaying ? "Pause" : "Play")

            Button {
                skipBounce += 1
                service.nextTrack()
            } label: {
                Image(systemName: "forward.fill")
                    .symbolEffect(.bounce, value: reduceMotion ? 0 : skipBounce)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Next track")
        }
        .font(.body.weight(.semibold))
        .foregroundStyle(.primary)
        .labelStyle(.iconOnly)
    }

    private func clampedPosition(_ track: NowPlaying) -> Double {
        min(max(track.position, 0), max(track.duration, 1))
    }

    private func clock(_ time: TimeInterval) -> String {
        let total = max(0, Int(time.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
