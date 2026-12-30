import AppKit
import SwiftUI

/// Soft color field behind the glass. Extracted in the view so music services stay unchanged.
struct PanelBackdrop: View {
    var artwork: NSImage?
    var artworkKey: String?
    var notchHeight: CGFloat
    var size: CGSize

    @PerchState private var primary = Color.accentColor
    @PerchState private var secondary = Color.accentColor.opacity(0.6)

    var body: some View {
        ZStack(alignment: .top) {
            Color.black
            wash
                .padding(.top, notchHeight)
            fade
        }
        .frame(width: size.width, height: size.height)
        .clipShape(panelShape)
        .onAppear(perform: refreshPalette)
        .onChange(of: artworkKey) { _, _ in
            refreshPalette()
        }
    }

    private var wash: some View {
        LinearGradient(
            colors: [
                primary.opacity(artwork == nil ? 0.22 : 0.42),
                secondary.opacity(artwork == nil ? 0.10 : 0.28),
                Color.black.opacity(0.2)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .blur(radius: 48)
        .opacity(0.95)
    }

    /// Keeps the physical notch band black, then eases into the color wash.
    private var fade: some View {
        VStack(spacing: 0) {
            Color.black
                .frame(height: notchHeight)
            LinearGradient(
                colors: [.black, .black.opacity(0)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 28)
            Spacer(minLength: 0)
        }
    }

    private var panelShape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            topLeadingRadius: 0,
            bottomLeadingRadius: 18,
            bottomTrailingRadius: 18,
            topTrailingRadius: 0,
            style: .continuous
        )
    }

    private func refreshPalette() {
        guard let artwork, let pair = ArtworkPalette.pair(from: artwork) else {
            primary = Color.accentColor
            secondary = Color.accentColor.opacity(0.55)
            return
        }
        primary = pair.0
        secondary = pair.1
    }
}

enum ArtworkPalette {
    static func pair(from image: NSImage) -> (Color, Color)? {
        guard let tiff = image.tiffRepresentation,
              let source = NSBitmapImageRep(data: tiff) else { return nil }

        let width = 24
        let height = 24
        guard let scaled = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: width,
            pixelsHigh: height,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return nil }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: scaled)
        source.draw(in: NSRect(x: 0, y: 0, width: width, height: height))
        NSGraphicsContext.restoreGraphicsState()

        var buckets: [(score: CGFloat, color: NSColor)] = []
        for y in 0..<height {
            for x in 0..<width {
                guard let color = scaled.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
                var hue: CGFloat = 0
                var saturation: CGFloat = 0
                var brightness: CGFloat = 0
                var alpha: CGFloat = 0
                color.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
                guard alpha > 0.4, brightness > 0.12, brightness < 0.92 else { continue }
                let score = saturation * 0.7 + brightness * 0.3
                buckets.append((score, color))
            }
        }
        let ranked = buckets.sorted { $0.score > $1.score }
        guard let first = ranked.first else { return nil }
        let second = ranked.dropFirst(8).first?.color ?? first.color.blended(withFraction: 0.35, of: .black) ?? first.color
        return (Color(nsColor: first.color), Color(nsColor: second))
    }
}
