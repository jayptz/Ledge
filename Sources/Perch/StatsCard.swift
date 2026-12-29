import SwiftUI

struct StatsCard: View {
    @ObservedObject var service: SystemStatsService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        WidgetChrome(title: "Memory", accessibilityLabel: accessibilityText) {
            if let stats = service.stats {
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(format(stats.memoryUsedGB)) / \(format(stats.memoryTotalGB)) GB")
                        .font(.system(.headline, design: .rounded))
                        .perchNumeric()
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    Gauge(value: stats.memoryFraction) {
                        Text("Memory")
                    }
                    .gaugeStyle(.accessoryLinear)
                    .tint(.accentColor)
                    .labelsHidden()

                    HStack(spacing: 8) {
                        Gauge(value: stats.cpuPercent, in: 0...100) {
                            Text("CPU")
                        } currentValueLabel: {
                            Text("\(Int(stats.cpuPercent.rounded()))")
                                .font(.system(.caption2, design: .rounded).weight(.semibold))
                                .perchNumeric()
                        }
                        .gaugeStyle(.accessoryCircular)
                        .tint(.accentColor)
                        .labelsHidden()
                        .frame(width: 36, height: 36)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("CPU")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .textCase(.uppercase)
                            Text("\(Int(stats.cpuPercent.rounded()))%")
                                .font(.system(.headline, design: .rounded))
                                .perchNumeric()
                                .foregroundStyle(.primary)
                        }
                    }

                    Text("Disk \(format(stats.diskFreeGB)) GB free")
                        .font(.caption)
                        .perchNumeric()
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .animation(PerchMotion.animation(reduceMotion: reduceMotion), value: stats.cpuPercent)
                .animation(PerchMotion.animation(reduceMotion: reduceMotion), value: stats.memoryFraction)
            } else {
                Text("Reading…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var accessibilityText: String {
        guard let stats = service.stats else { return "Memory, reading" }
        return "Memory \(format(stats.memoryUsedGB)) of \(format(stats.memoryTotalGB)) gigabytes, CPU \(Int(stats.cpuPercent.rounded())) percent, disk \(format(stats.diskFreeGB)) gigabytes free"
    }

    private func format(_ value: Double) -> String {
        String(format: "%.1f", value)
    }
}
