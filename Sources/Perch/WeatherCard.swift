import SwiftUI

struct WeatherCard: View {
    @ObservedObject var service: WeatherService

    var body: some View {
        WidgetChrome(title: Config.weatherLocationName) {
            if let weather = service.weather {
                VStack(alignment: .leading, spacing: 6) {
                    Image(systemName: weather.symbolName)
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(.white)
                        .symbolRenderingMode(.hierarchical)
                    Text("\(weather.temperatureC)°")
                        .font(.system(size: 26, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                    Text(weather.conditionText)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.62))
                        .lineLimit(1)
                }
            } else if service.failed {
                Text("Unavailable")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.45))
            } else {
                Text("Loading…")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.45))
            }
        }
    }
}
