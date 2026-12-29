import CoreGraphics

/// Open panel size comes from this layout: one wide music card, then a row of tiles.
enum NotchLayout {
    static let width: CGFloat = 760
    static let musicHeight: CGFloat = 112
    static let tileHeight: CGFloat = 126
    static let inset: CGFloat = 12
    static let spacing: CGFloat = 8
    static let timerEarWidth: CGFloat = 54

    static func openSize(for notch: CGSize) -> CGSize {
        CGSize(
            width: max(width, notch.width + 96),
            height: notch.height + inset + musicHeight + spacing + tileHeight + inset
        )
    }
}
