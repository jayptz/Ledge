import SwiftUI

struct StatsCard: View {
    @ObservedObject var service: SystemStatsService

    var body: some View {
        WidgetChrome(title: "Memory") {
            if let stats = service.stats {
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(format(stats.memoryUsedGB)) / \(format(stats.memoryTotalGB)) GB")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    StatBar(fraction: stats.memoryFraction)

                    Text("CPU \(Int(stats.cpuPercent.rounded()))%")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.78))

                    Text("Disk \(format(stats.diskFreeGB)) GB free")
                        .font(.system(size: 10, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.5))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            } else {
                Text("Reading…")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.45))
            }
        }
    }

    private func format(_ value: Double) -> String {
        String(format: "%.1f", value)
    }
}

private struct StatBar: View {
    var fraction: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.12))
                Capsule()
                    .fill(Color.white.opacity(0.82))
                    .frame(width: max(4, geo.size.width * CGFloat(min(1, max(0, fraction)))))
            }
        }
        .frame(height: 4)
    }
}
