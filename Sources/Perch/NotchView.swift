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
                openBackdrop
            }
            widgets
                .padding(.top, model.notchSize.height)
                .opacity(model.isOpen ? 1 : 0)
                .animation(
                    PerchMotion.animation(reduceMotion: reduceMotion)
                        .delay(model.isOpen && !reduceMotion ? 0.14 : 0),
                    value: model.isOpen
                )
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

    /// Solid black so the open panel merges with the notch and text behind the tiles cannot show through.
    private var openBackdrop: some View {
        UnevenRoundedRectangle(
            topLeadingRadius: 0,
            bottomLeadingRadius: 18,
            bottomTrailingRadius: 18,
            topTrailingRadius: 0,
            style: .continuous
        )
        .fill(Color.black)
        .frame(width: model.openSize.width, height: model.openSize.height)
    }

    /// Fixed to the open size so the window animation clips the cards instead of squishing them.
    /// The top inset is the physical notch: those pixels are not on the display.
    private var widgets: some View {
        WidgetGlassGroup(isVisible: model.isOpen) {
            VStack(spacing: NotchLayout.spacing) {
                MusicCard(service: music, lyrics: lyrics)
                    .frame(height: NotchLayout.musicHeight)
                tileRow {
                    BatteryCard(service: battery)
                    MemoryCard(service: stats)
                    CPUCard(service: stats)
                }
                tileRow {
                    WeatherCard(service: weather)
                    FocusTimerCard(service: focus)
                    DateCard()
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
            VStack(alignment: .leading, spacing: 8) {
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
