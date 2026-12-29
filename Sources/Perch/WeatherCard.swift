import SwiftUI

struct WeatherCard: View {
    @ObservedObject var service: WeatherService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        WidgetChrome(title: Config.weatherLocationName, accessibilityLabel: accessibilityText) {
            if let weather = service.weather {
                VStack(alignment: .leading, spacing: 8) {
                    Image(systemName: weather.symbolName)
                        .font(.title2)
                        .symbolRenderingMode(.multicolor)
                    Text("\(weather.temperatureC)°")
                        .font(.system(.title, design: .rounded).weight(.semibold))
                        .perchNumeric()
                        .foregroundStyle(.primary)
                    Text(weather.conditionText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .animation(PerchMotion.animation(reduceMotion: reduceMotion), value: weather.temperatureC)
            } else if service.failed {
                Text("Unavailable")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("Loading…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var accessibilityText: String {
        if let weather = service.weather {
            return "\(Config.weatherLocationName), \(weather.temperatureC) degrees, \(weather.conditionText)"
        }
        if service.failed {
            return "\(Config.weatherLocationName), weather unavailable"
        }
        return "\(Config.weatherLocationName), weather loading"
    }
}
