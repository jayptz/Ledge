import SwiftUI

struct NotchView: View {
    @ObservedObject var model: NotchModel
    @ObservedObject var battery: BatteryService
    @ObservedObject var stats: SystemStatsService
    @ObservedObject var weather: WeatherService
    @ObservedObject var music: MusicService
    @ObservedObject var lyrics: LyricsService
    @ObservedObject var focus: FocusTimerService

    var body: some View {
        notchShape
            .fill(Color.black)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .top) {
                widgets
                    .padding(.top, model.notchSize.height)
                    .opacity(model.isOpen ? 1 : 0)
                    .animation(
                        .easeOut(duration: 0.16).delay(model.isOpen ? 0.14 : 0),
                        value: model.isOpen
                    )
            }
            .overlay(alignment: .trailing) {
                collapsedCountdown
            }
            .clipShape(notchShape)
            .animation(.spring(response: 0.4, dampingFraction: 0.78), value: model.isOpen)
            .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private var collapsedCountdown: some View {
        if !model.isOpen, model.collapsedEarWidth > 0 {
            Text(focus.countdownText)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.92))
                .frame(width: model.collapsedEarWidth, height: model.notchSize.height)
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
        HStack(alignment: .top, spacing: 8) {
            BatteryCard(service: battery)
                .frame(minWidth: 168, idealWidth: 196, maxWidth: 220)
            StatsCard(service: stats)
            WeatherCard(service: weather)
            MusicCard(service: music, lyrics: lyrics)
            FocusTimerCard(service: focus)
            DateCard()
                .frame(width: 96)
        }
        .padding(.top, 8)
        .padding(.horizontal, 12)
        .padding(.bottom, 12)
        .frame(
            width: model.openSize.width,
            height: max(0, model.openSize.height - model.notchSize.height),
            alignment: .top
        )
    }
}

struct WidgetChrome<Content: View>: View {
    var title: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.4))
            content()
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct DateCard: View {
    var body: some View {
        WidgetChrome(title: "Date") {
            TimelineView(.everyMinute) { context in
                VStack(alignment: .leading, spacing: 0) {
                    Text(context.date.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.5))
                    Text(context.date.formatted(.dateTime.day()))
                        .font(.system(size: 28, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                    Text(context.date.formatted(.dateTime.month(.abbreviated)))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.72))
                }
            }
        }
    }
}

struct PlaceholderCard: View {
    var title: String
    var symbol: String

    var body: some View {
        WidgetChrome(title: title) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(.white.opacity(0.28))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
    }
}
