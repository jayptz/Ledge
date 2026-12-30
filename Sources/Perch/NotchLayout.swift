import CoreGraphics

/// Open panel size comes from this layout: one wide music card, then two rows of three tiles.
enum NotchLayout {
    static let width: CGFloat = 760
    static let musicHeight: CGFloat = 160
    static let tileHeight: CGFloat = 136
    static let tileColumns = 3
    static let tileRows = 2
    static let inset: CGFloat = 12
    static let bottomInset: CGFloat = 14
    static let spacing: CGFloat = 8
    static let tilePadding: CGFloat = 12
    static let tileRadius: CGFloat = 16
    static let innerRadius: CGFloat = 10
    static let timerEarWidth: CGFloat = 54
    static let barHeight: CGFloat = 4

    static var tileWidth: CGFloat {
        let gaps = CGFloat(tileColumns - 1) * spacing
        return (width - inset * 2 - gaps) / CGFloat(tileColumns)
    }

    static func openSize(for notch: CGSize) -> CGSize {
        let tiles = CGFloat(tileRows) * tileHeight + CGFloat(tileRows - 1) * spacing
        return CGSize(
            width: max(width, notch.width + 96),
            height: notch.height + inset + musicHeight + spacing + tiles + bottomInset
        )
    }
}
