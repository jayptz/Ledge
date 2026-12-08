import SwiftUI

struct BatteryCard: View {
    @ObservedObject var service: BatteryService

    var body: some View {
        WidgetChrome(title: "Battery") {
            VStack(alignment: .leading, spacing: 6) {
                if let mac = service.mac {
                    HStack(alignment: .center, spacing: 6) {
                        Image(systemName: mac.symbolName)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(mac.tint)
                        Text("\(mac.percent)%")
                            .font(.system(size: 22, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(mac.tint)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(mac.percent) percent, \(mac.statusText)")

                    Text(mac.statusText)
                        .font(.system(size: 11, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.62))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                } else {
                    HStack(spacing: 6) {
                        Image(systemName: "powerplug.fill")
                        Text("No Battery")
                    }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.75))
                    .accessibilityElement(children: .combine)
                }

                if let buds = service.airPods, buds.hasAnyLevel {
                    AirPodsLevels(buds: buds)
                }

                Spacer(minLength: 0)
            }
        }
    }
}

private extension MacBattery {
    var tint: Color {
        if isCharging { return Color(red: 0.55, green: 0.90, blue: 0.50) }
        if percent <= 10 { return Color(red: 1, green: 0.42, blue: 0.38) }
        if percent <= 20 { return Color(red: 1, green: 0.72, blue: 0.35) }
        return .white
    }
}

private struct AirPodsLevels: View {
    var buds: AirPodsBattery

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: buds.symbolName)
                .font(.system(size: 11, weight: .semibold))
            if buds.left == nil, buds.right == nil, let single = buds.single {
                Text("\(single)%")
            } else {
                level("L", buds.left)
                level("R", buds.right)
                level("C", buds.caseLevel)
            }
        }
        .font(.system(size: 11, weight: .medium, design: .rounded))
        .monospacedDigit()
        .foregroundStyle(.white.opacity(0.78))
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(buds.accessibilityLabel)
    }

    @ViewBuilder
    private func level(_ label: String, _ value: Int?) -> some View {
        if let value {
            Text("\(label) \(value)")
        }
    }
}
