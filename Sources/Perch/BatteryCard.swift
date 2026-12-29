import SwiftUI

struct BatteryCard: View {
    @ObservedObject var service: BatteryService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        WidgetChrome(title: "Battery", accessibilityLabel: accessibilityText) {
            VStack(alignment: .leading, spacing: 8) {
                if let mac = service.mac {
                    HStack(alignment: .center, spacing: 8) {
                        Gauge(value: Double(mac.percent), in: 0...100) {
                            Text("Battery")
                        } currentValueLabel: {
                            Text("\(mac.percent)")
                                .font(.system(.caption2, design: .rounded).weight(.semibold))
                                .perchNumeric()
                        }
                        .gaugeStyle(.accessoryCircular)
                        .tint(mac.tint)
                        .labelsHidden()
                        .frame(width: 44, height: 44)

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 4) {
                                Image(
                                    systemName: mac.isCharging ? "battery.100percent.bolt" : "battery.100percent",
                                    variableValue: Double(mac.percent) / 100
                                )
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(mac.tint)
                                .symbolEffect(.pulse, options: .repeating, isActive: mac.isCharging && !reduceMotion)
                                Text("\(mac.percent)%")
                                    .font(.system(.title2, design: .rounded).weight(.semibold))
                                    .perchNumeric()
                                    .foregroundStyle(.primary)
                            }
                            Text(mac.statusText)
                                .font(.caption)
                                .perchNumeric()
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                    }
                    .animation(PerchMotion.animation(reduceMotion: reduceMotion), value: mac.percent)
                } else {
                    HStack(spacing: 6) {
                        Image(systemName: "powerplug.fill")
                            .symbolRenderingMode(.hierarchical)
                        Text("No Battery")
                    }
                    .font(.headline)
                    .foregroundStyle(.secondary)
                }

                if let buds = service.airPods, buds.hasAnyLevel {
                    AirPodsLevels(buds: buds)
                }

                Spacer(minLength: 0)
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

private struct AirPodsLevels: View {
    var buds: AirPodsBattery
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: buds.symbolName)
                .font(.caption.weight(.semibold))
                .symbolRenderingMode(.hierarchical)
            if buds.left == nil, buds.right == nil, let single = buds.single {
                Text("\(single)%")
                    .perchNumeric()
            } else {
                level("L", buds.left)
                level("R", buds.right)
                level("C", buds.caseLevel)
            }
        }
        .font(.system(.caption, design: .rounded).weight(.medium))
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .animation(PerchMotion.animation(reduceMotion: reduceMotion), value: buds)
    }

    @ViewBuilder
    private func level(_ label: String, _ value: Int?) -> some View {
        if let value {
            Text("\(label) \(value)")
                .perchNumeric()
        }
    }
}
