import SwiftUI

struct WeatherCard: View {
    @ObservedObject var service: WeatherService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        SmallTile(label: "Weather", symbol: "cloud", accessibilityLabel: accessibilityText) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                TileValue(text: temperatureText)
                if let weather = service.weather {
                    Image(systemName: weather.symbolName)
                        .font(.title3)
                        .symbolRenderingMode(.multicolor)
                }
            }
            .animation(PerchMotion.animation(reduceMotion: reduceMotion), value: service.weather?.temperatureC)
        } detail: {
            Text(detailText)
                .perchNumeric()
        }
    }

    private var temperatureText: String {
        guard let weather = service.weather else { return "—" }
        return "\(weather.temperatureC)°"
    }

    private var detailText: String {
        if let weather = service.weather {
            return weather.detailText
        }
        return service.failed ? "Unavailable" : "Loading…"
    }

    private var accessibilityText: String {
        if let weather = service.weather {
            return "\(Config.weatherLocationName), \(weather.temperatureC) degrees, \(weather.detailText)"
        }
        if service.failed {
            return "\(Config.weatherLocationName), weather unavailable"
        }
        return "\(Config.weatherLocationName), weather loading"
    }
}
