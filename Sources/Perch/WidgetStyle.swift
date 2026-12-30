import AppKit
import SwiftUI

/// The macOS 27 SDK turns `@State` into a macro. Command Line Tools do not ship
/// the SwiftUIMacros plugin, so this alias keeps the property-wrapper form.
typealias PerchState<Value> = SwiftUI.State<Value>

enum PerchMotion {
    static func animation(reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeInOut(duration: 0.18) : .spring(duration: 0.35, bounce: 0.2)
    }

    static func stagger(reduceMotion: Bool, index: Int) -> Animation {
        let base = animation(reduceMotion: reduceMotion)
        guard !reduceMotion else { return base }
        return base.delay(Double(index) * 0.03)
    }
}

enum NotchGlass {
    static var tileShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: NotchLayout.tileRadius, style: .continuous)
    }

    static var innerShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: NotchLayout.innerRadius, style: .continuous)
    }
}

/// Shared Liquid Glass for the music card and the small tiles.
struct GlassPlate<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        content()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .modifier(PerchGlassSurface(reduceTransparency: reduceTransparency))
    }
}

struct WidgetGlassGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if #available(macOS 26.0, *), !reduceTransparency {
            // Spacing stays below the tile gap so neighboring glass does not merge at rest.
            GlassEffectContainer(spacing: 6) {
                content()
            }
        } else {
            content()
        }
    }
}

private struct PerchGlassSurface: ViewModifier {
    var reduceTransparency: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *), !reduceTransparency {
            content.glassEffect(.regular.tint(.black.opacity(0.3)), in: .rect(cornerRadius: NotchLayout.tileRadius))
        } else {
            content.background(
                .ultraThinMaterial,
                in: RoundedRectangle(cornerRadius: NotchLayout.tileRadius, style: .continuous)
            )
        }
    }
}

struct PerchGlassButton: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @ViewBuilder
    func body(content: Content) -> some View {
        if reduceTransparency {
            content.buttonStyle(.bordered)
        } else if #available(macOS 26.0, *) {
            content.buttonStyle(.glass)
        } else {
            content.buttonStyle(.bordered)
        }
    }
}

struct PerchInnerClip: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content.clipShape(
                ConcentricRectangle(
                    corners: .concentric(minimum: .fixed(NotchLayout.innerRadius)),
                    isUniform: true
                )
            )
        } else {
            content.clipShape(NotchGlass.innerShape)
        }
    }
}

struct PerchContainerShape: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content.containerShape(NotchGlass.tileShape)
        } else {
            content
        }
    }
}

struct TileReveal: ViewModifier {
    var isOpen: Bool
    var index: Int
    var reduceMotion: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(reduceMotion || isOpen ? 1 : 0.96)
            .opacity(isOpen ? 1 : 0)
            .animation(PerchMotion.stagger(reduceMotion: reduceMotion, index: isOpen ? index : 0), value: isOpen)
    }
}

extension View {
    func perchGlassButton() -> some View {
        modifier(PerchGlassButton())
    }

    func perchInnerClip() -> some View {
        modifier(PerchInnerClip())
    }

    func perchContainerShape() -> some View {
        modifier(PerchContainerShape())
    }

    func perchNumeric() -> some View {
        monospacedDigit()
            .contentTransition(.numericText())
    }

    func tileReveal(isOpen: Bool, index: Int, reduceMotion: Bool) -> some View {
        modifier(TileReveal(isOpen: isOpen, index: index, reduceMotion: reduceMotion))
    }
}
