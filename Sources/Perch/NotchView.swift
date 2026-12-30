import SwiftUI

struct NotchView: View {
    @ObservedObject var model: NotchModel
    @ObservedObject var battery: BatteryService
    @ObservedObject var stats: SystemStatsService
    @ObservedObject var weather: WeatherService
    @ObservedObject var music: MusicService
    @ObservedObject var lyrics: LyricsService
    @ObservedObject var focus: FocusTimerService

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .top) {
            if model.isOpen {
                PanelBackdrop(
                    artwork: music.nowPlaying?.artwork,
                    artworkKey: music.nowPlaying.map { "\($0.trackKey)|\($0.artwork != nil)" },
                    notchHeight: model.notchSize.height,
                    size: model.openSize
                )
            }
            widgets
                .padding(.top, model.notchSize.height)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .trailing) {
            collapsedCountdown
        }
        .animation(PerchMotion.animation(reduceMotion: reduceMotion), value: model.isOpen)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private var collapsedCountdown: some View {
        if !model.isOpen, model.collapsedEarWidth > 0 {
            Text(focus.countdownText)
                .font(.system(.caption, design: .rounded).weight(.semibold))
                .perchNumeric()
                .foregroundStyle(.primary)
                .frame(width: model.collapsedEarWidth, height: model.notchSize.height)
                .background(Color.black)
                .accessibilityLabel("Focus timer \(focus.countdownText)")
        }
    }

    /// Fixed to the open size so the window animation clips the cards instead of squishing them.
    /// The top inset is the physical notch: those pixels are not on the display.
    private var widgets: some View {
        WidgetGlassGroup {
            VStack(spacing: NotchLayout.spacing) {
                MusicCard(service: music, lyrics: lyrics)
                    .frame(height: NotchLayout.musicHeight)
                    .tileReveal(isOpen: model.isOpen, index: 0, reduceMotion: reduceMotion)
                tileRow {
                    BatteryCard(service: battery)
                        .tileReveal(isOpen: model.isOpen, index: 1, reduceMotion: reduceMotion)
                    MemoryCard(service: stats)
                        .tileReveal(isOpen: model.isOpen, index: 2, reduceMotion: reduceMotion)
                    CPUCard(service: stats)
                        .tileReveal(isOpen: model.isOpen, index: 3, reduceMotion: reduceMotion)
                }
                tileRow {
                    WeatherCard(service: weather)
                        .tileReveal(isOpen: model.isOpen, index: 4, reduceMotion: reduceMotion)
                    FocusTimerCard(service: focus)
                        .tileReveal(isOpen: model.isOpen, index: 5, reduceMotion: reduceMotion)
                    DateCard()
                        .tileReveal(isOpen: model.isOpen, index: 6, reduceMotion: reduceMotion)
                }
            }
        }
        .padding(.top, NotchLayout.inset)
        .padding(.horizontal, NotchLayout.inset)
        .padding(.bottom, NotchLayout.bottomInset)
        .frame(
            width: model.openSize.width,
            height: max(0, model.openSize.height - model.notchSize.height),
            alignment: .top
        )
    }

    private func tileRow<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .top, spacing: NotchLayout.spacing) {
            content()
        }
        .frame(height: NotchLayout.tileHeight)
    }
}

struct WidgetChrome<Content: View>: View {
    var title: String
    var accessibilityLabel: String
    @ViewBuilder var content: () -> Content

    init(title: String, accessibilityLabel: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.accessibilityLabel = accessibilityLabel ?? title
        self.content = content
    }

    var body: some View {
        GlassPlate {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)
                content()
            }
            .padding(NotchLayout.tilePadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .perchContainerShape()
            .accessibilityElement(children: .combine)
            .accessibilityLabel(accessibilityLabel)
        }
    }
}

struct DateCard: View {
    var body: some View {
        TimelineView(.everyMinute) { context in
            SmallTile(
                label: "Date",
                symbol: "calendar",
                accessibilityLabel: context.date.formatted(.dateTime.weekday(.wide).month(.wide).day().hour().minute())
            ) {
                TileValue(text: context.date.formatted(.dateTime.weekday(.abbreviated).day()))
            } detail: {
                Text(context.date.formatted(.dateTime.hour().minute()))
                    .perchNumeric()
            }
        }
    }
}
