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
            notchBackdrop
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
        .clipShape(CollapsedNotchClip(isOpen: model.isOpen, bottomRadius: bottomRadius))
        .animation(PerchMotion.animation(reduceMotion: reduceMotion), value: model.isOpen)
        .preferredColorScheme(.dark)
    }

    /// Collapsed, the curved black drop merges with the hardware notch.
    /// Open, the window stays clear so the menu bar and desktop show through above the tiles.
    @ViewBuilder
    private var notchBackdrop: some View {
        if !model.isOpen {
            notchShape
                .fill(Color.black)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private var collapsedCountdown: some View {
        if !model.isOpen, model.collapsedEarWidth > 0 {
            Text(focus.countdownText)
                .font(.system(.caption, design: .rounded).weight(.semibold))
                .perchNumeric()
                .foregroundStyle(.primary)
                .frame(width: model.collapsedEarWidth, height: model.notchSize.height)
                .accessibilityLabel("Focus timer \(focus.countdownText)")
        }
    }

    private var notchShape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            topLeadingRadius: 0,
            bottomLeadingRadius: bottomRadius,
            bottomTrailingRadius: bottomRadius,
            topTrailingRadius: 0,
            style: .continuous
        )
    }

    private var bottomRadius: CGFloat {
        model.isOpen ? 18 : min(10, model.notchSize.height / 2)
    }

    /// Fixed to the open size so the window animation clips the cards instead of squishing them.
    /// The top inset is the physical notch: those pixels are not on the display.
    private var widgets: some View {
        WidgetGlassGroup(isVisible: model.isOpen) {
            VStack(spacing: NotchLayout.spacing) {
                MusicCard(service: music, lyrics: lyrics)
                    .frame(height: NotchLayout.musicHeight)
                HStack(alignment: .top, spacing: NotchLayout.spacing) {
                    BatteryCard(service: battery)
                    StatsCard(service: stats)
                    WeatherCard(service: weather)
                    FocusTimerCard(service: focus)
                    DateCard()
                }
                .frame(height: NotchLayout.tileHeight)
            }
        }
        .padding(.top, NotchLayout.inset)
        .padding(.horizontal, NotchLayout.inset)
        .padding(.bottom, NotchLayout.inset)
        .frame(
            width: model.openSize.width,
            height: max(0, model.openSize.height - model.notchSize.height),
            alignment: .top
        )
    }
}

/// Collapsed, clip to the curved notch drop. Open, leave the window rectangular and clear.
private struct CollapsedNotchClip: Shape {
    var isOpen: Bool
    var bottomRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        if isOpen {
            return Path(rect)
        }
        return UnevenRoundedRectangle(
            topLeadingRadius: 0,
            bottomLeadingRadius: bottomRadius,
            bottomTrailingRadius: bottomRadius,
            topTrailingRadius: 0,
            style: .continuous
        ).path(in: rect)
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
            WidgetChrome(
                title: "Date",
                accessibilityLabel: context.date.formatted(.dateTime.weekday(.wide).month(.wide).day())
            ) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(context.date.formatted(.dateTime.weekday(.abbreviated)))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.red)
                        .textCase(.uppercase)
                    Text(context.date.formatted(.dateTime.day()))
                        .font(.system(.title, design: .rounded).weight(.semibold))
                        .perchNumeric()
                        .foregroundStyle(.primary)
                    Text(context.date.formatted(.dateTime.month(.abbreviated)))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
