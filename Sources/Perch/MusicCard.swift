import AppKit
import SwiftUI

struct MusicCard: View {
    @ObservedObject var service: MusicService
    @ObservedObject var lyrics: LyricsService

    var body: some View {
        WidgetChrome(title: "Music") {
            if let track = service.nowPlaying {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .center, spacing: 10) {
                        artwork(track.artwork)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.title)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text(track.artist)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.white.opacity(0.62))
                                .lineLimit(1)
                        }
                        Spacer(minLength: 8)
                        controls(isPlaying: track.isPlaying)
                    }
                    if let display = lyrics.display(at: track.position) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(display.current)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.white.opacity(0.92))
                                .lineLimit(1)
                            if let next = display.next, !next.isEmpty {
                                Text(next)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.38))
                                    .lineLimit(1)
                            }
                        }
                    }
                }
            } else {
                Text("Not playing")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        }
    }

    private func artwork(_ image: NSImage?) -> some View {
        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                Image(systemName: "music.note")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white.opacity(0.35))
            }
        }
        .frame(width: 44, height: 44)
        .background(Color.white.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func controls(isPlaying: Bool) -> some View {
        HStack(spacing: 12) {
            Button(action: service.previousTrack) {
                Image(systemName: "backward.fill")
            }
            Button(action: service.playPause) {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
            }
            Button(action: service.nextTrack) {
                Image(systemName: "forward.fill")
            }
        }
        .buttonStyle(.plain)
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(.white.opacity(0.9))
    }
}
