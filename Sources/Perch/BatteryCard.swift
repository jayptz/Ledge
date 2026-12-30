import SwiftUI

struct BatteryCard: View {
    @ObservedObject var service: BatteryService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        SmallTile(label: "Battery", symbol: "battery.100percent", accessibilityLabel: accessibilityText) {
            if let mac = service.mac {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    TileValue(text: "\(mac.percent)%")
                    Image(systemName: "battery.100percent", variableValue: Double(mac.percent) / 100)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(mac.tint)
                        .symbolEffect(.pulse, options: .repeating, isActive: mac.isCharging && !reduceMotion)
                        .font(.title3)
                }
                .animation(PerchMotion.animation(reduceMotion: reduceMotion), value: mac.percent)
            } else {
                TileValue(text: "—")
            }
        } detail: {
            VStack(alignment: .leading, spacing: 1) {
                Text(service.mac?.statusText ?? "No battery")
                    .perchNumeric()
                if let buds = service.airPods, buds.hasAnyLevel {
                    Text(buds.shortLevels)
                        .perchNumeric()
                }
            }
        }
    }

    private var accessibilityText: String {
        var parts: [String] = []
        if let mac = service.mac {
            parts.append("Battery \(mac.percent) percent, \(mac.statusText)")
        } else {
            parts.append("No battery")
        }
        if let buds = service.airPods, buds.hasAnyLevel {
            parts.append(buds.accessibilityLabel)
        }
        return parts.joined(separator: ", ")
    }
}

private extension MacBattery {
    var tint: Color {
        if isCharging { return .green }
        if percent <= 20 { return .red }
        return .primary
    }
}

private extension AirPodsBattery {
    var shortLevels: String {
        if left == nil, right == nil, let single {
            return "\(single)%"
        }
        var parts: [String] = []
        if let left { parts.append("L \(left)") }
        if let right { parts.append("R \(right)") }
        if parts.isEmpty, let caseLevel { parts.append("Case \(caseLevel)") }
        return parts.joined(separator: "  ")
    }
}
