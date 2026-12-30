import Combine
import Foundation

struct WeatherSnapshot: Equatable, Sendable {
    var temperatureC: Int
    var weatherCode: Int
    var isDay: Bool
    var highC: Int?
    var lowC: Int?
    var feelsLikeC: Int?

    var detailText: String {
        if let highC, let lowC {
            return "H \(highC)°  L \(lowC)°"
        }
        if let feelsLikeC {
            return "Feels \(feelsLikeC)°"
        }
        return conditionText
    }

    var symbolName: String {
        WeatherSymbol.name(for: weatherCode, isDay: isDay)
    }

    var conditionText: String {
        WeatherSymbol.label(for: weatherCode)
    }
}

final class WeatherService: ObservableObject {
    @Published private(set) var weather: WeatherSnapshot?
    @Published private(set) var failed = false

    private var isMonitoring = false
    private var timer: Timer?
    private var task: Task<Void, Never>?

    func setMonitoring(_ monitoring: Bool) {
        dispatchPrecondition(condition: .onQueue(.main))
        guard monitoring != isMonitoring else { return }
        isMonitoring = monitoring
        if monitoring {
            refresh()
            let timer = Timer(timeInterval: 15 * 60, repeats: true) { [weak self] _ in
                self?.refresh()
            }
            timer.tolerance = 30
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        } else {
            timer?.invalidate()
            timer = nil
            task?.cancel()
            task = nil
        }
    }

    private func refresh() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard isMonitoring else { return }
        task?.cancel()
        task = Task { [weak self] in
            let result = await WeatherClient.fetch()
            await MainActor.run { [weak self] in
                guard let self, self.isMonitoring, !Task.isCancelled else { return }
                switch result {
                case .success(let snapshot):
                    self.failed = false
                    if snapshot != self.weather {
                        self.weather = snapshot
                    }
                case .failure:
                    self.failed = self.weather == nil
                }
            }
        }
    }
}

private enum WeatherClient {
    static func fetch() async -> Result<WeatherSnapshot, Error> {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: String(Config.weatherLatitude)),
            URLQueryItem(name: "longitude", value: String(Config.weatherLongitude)),
            URLQueryItem(name: "current", value: "temperature_2m,apparent_temperature,weather_code,is_day"),
            URLQueryItem(name: "daily", value: "temperature_2m_max,temperature_2m_min"),
            URLQueryItem(name: "forecast_days", value: "1"),
            URLQueryItem(name: "timezone", value: "auto")
        ]
        guard let url = components?.url else {
            return .failure(URLError(.badURL))
        }

        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return .failure(URLError(.badServerResponse))
            }
            let decoded = try JSONDecoder().decode(OpenMeteoResponse.self, from: data)
            let rounded = decoded.current.temperature_2m.rounded()
            let normalized = rounded == 0 ? 0 : Int(rounded)
            return .success(
                WeatherSnapshot(
                    temperatureC: normalized,
                    weatherCode: decoded.current.weather_code,
                    isDay: decoded.current.is_day == 1,
                    highC: decoded.daily?.temperature_2m_max.first.map(Self.rounded),
                    lowC: decoded.daily?.temperature_2m_min.first.map(Self.rounded),
                    feelsLikeC: decoded.current.apparent_temperature.map(Self.rounded)
                )
            )
        } catch {
            return .failure(error)
        }
    }

    private static func rounded(_ value: Double) -> Int {
        let rounded = value.rounded()
        return rounded == 0 ? 0 : Int(rounded)
    }
}

private struct OpenMeteoResponse: Decodable {
    var current: Current
    var daily: Daily?

    struct Current: Decodable {
        var temperature_2m: Double
        var apparent_temperature: Double?
        var weather_code: Int
        var is_day: Int
    }

    struct Daily: Decodable {
        var temperature_2m_max: [Double]
        var temperature_2m_min: [Double]
    }
}

private enum WeatherSymbol {
    static func name(for code: Int, isDay: Bool) -> String {
        switch code {
        case 0:
            return isDay ? "sun.max.fill" : "moon.stars.fill"
        case 1:
            return isDay ? "sun.max.fill" : "moon.fill"
        case 2:
            return isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3:
            return "cloud.fill"
        case 45, 48:
            return "cloud.fog.fill"
        case 51, 53, 55, 56, 57:
            return "cloud.drizzle.fill"
        case 61, 63, 66, 80, 81:
            return "cloud.rain.fill"
        case 65, 67, 82:
            return "cloud.heavyrain.fill"
        case 71, 73, 77, 85:
            return "cloud.snow.fill"
        case 75, 86:
            return "cloud.snow.fill"
        case 95, 96, 97, 99:
            return "cloud.bolt.rain.fill"
        default:
            return "cloud.fill"
        }
    }

    static func label(for code: Int) -> String {
        switch code {
        case 0: return "Clear"
        case 1: return "Mostly Clear"
        case 2: return "Partly Cloudy"
        case 3: return "Overcast"
        case 45, 48: return "Fog"
        case 51, 53, 55: return "Drizzle"
        case 56, 57: return "Freezing Drizzle"
        case 61, 63, 80, 81: return "Rain"
        case 65, 82: return "Heavy Rain"
        case 66, 67: return "Freezing Rain"
        case 71, 73, 77, 85: return "Snow"
        case 75, 86: return "Heavy Snow"
        case 95, 96, 97, 99: return "Thunderstorm"
        default: return "Weather"
        }
    }
}
