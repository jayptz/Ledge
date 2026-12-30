import SwiftUI

struct MemoryCard: View {
    @ObservedObject var service: SystemStatsService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        SmallTile(label: "Memory", symbol: "memorychip", accessibilityLabel: accessibilityText) {
            VStack(alignment: .leading, spacing: 6) {
                TileValue(text: memoryText)
                CapsuleBar(fraction: service.stats?.memoryFraction ?? 0)
            }
            .animation(PerchMotion.animation(reduceMotion: reduceMotion), value: service.stats?.memoryFraction)
        } detail: {
            Text(diskText)
                .perchNumeric()
        }
    }

    private var memoryText: String {
        guard let stats = service.stats else { return "—" }
        return "\(format(stats.memoryUsedGB)) / \(format(stats.memoryTotalGB)) GB"
    }

    private var diskText: String {
        guard let stats = service.stats else { return "Reading…" }
        return "Disk \(format(stats.diskFreeGB)) GB free"
    }

    private var accessibilityText: String {
        guard let stats = service.stats else { return "Memory, reading" }
        return "Memory \(format(stats.memoryUsedGB)) of \(format(stats.memoryTotalGB)) gigabytes, disk \(format(stats.diskFreeGB)) gigabytes free"
    }

    private func format(_ value: Double) -> String {
        String(format: "%.1f", value)
    }
}

struct CPUCard: View {
    @ObservedObject var service: SystemStatsService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        SmallTile(label: "CPU", symbol: "cpu", accessibilityLabel: accessibilityText) {
            VStack(alignment: .leading, spacing: 6) {
                TileValue(text: cpuText)
                CapsuleBar(fraction: (service.stats?.cpuPercent ?? 0) / 100)
            }
            .animation(PerchMotion.animation(reduceMotion: reduceMotion), value: service.stats?.cpuPercent)
        } detail: {
            Text(coreText)
        }
    }

    private var cpuText: String {
        guard let stats = service.stats else { return "—" }
        return "\(Int(stats.cpuPercent.rounded()))%"
    }

    private var coreText: String {
        let cores = ProcessInfo.processInfo.processorCount
        return cores == 1 ? "1 core" : "\(cores) cores"
    }

    private var accessibilityText: String {
        guard let stats = service.stats else { return "CPU, reading" }
        return "CPU \(Int(stats.cpuPercent.rounded())) percent, \(coreText)"
    }
}
