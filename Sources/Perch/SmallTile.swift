import SwiftUI

/// Shared chrome for the six small tiles. The music card keeps its own layout.
struct SmallTile<Middle: View, Detail: View>: View {
    var label: String
    var symbol: String
    var accessibilityLabel: String
    @ViewBuilder var middle: () -> Middle
    @ViewBuilder var detail: () -> Detail

    var body: some View {
        GlassPlate {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Image(systemName: symbol)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(label)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                        .lineLimit(1)
                }
                middle()
                Spacer(minLength: 0)
                detail()
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(NotchLayout.tilePadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .clipped()
            .accessibilityElement(children: .combine)
            .accessibilityLabel(accessibilityLabel)
        }
    }
}

struct TileValue: View {
    var text: String

    var body: some View {
        Text(text)
            .font(.system(.title3, design: .rounded).weight(.semibold))
            .perchNumeric()
            .foregroundStyle(.primary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}

/// Thin capsule meter. No label, so it cannot collide with the value above it.
struct CapsuleBar: View {
    var fraction: Double
    var tint: Color = .accentColor

    var body: some View {
        GeometryReader { geo in
            let clamped = min(max(fraction, 0), 1)
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.16))
                Capsule()
                    .fill(tint)
                    .frame(width: max(NotchLayout.barHeight, geo.size.width * clamped))
            }
        }
        .frame(height: NotchLayout.barHeight)
        .accessibilityHidden(true)
    }
}
