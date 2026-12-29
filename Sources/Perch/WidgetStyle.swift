import SwiftUI

enum PerchMotion {
    static func animation(reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeInOut(duration: 0.18) : .spring(duration: 0.35, bounce: 0.2)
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

/// Liquid Glass on macOS 26, ultra-thin material earlier, solid fill when Reduce Transparency is on.
struct WidgetGlassBackground: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @ViewBuilder
    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(Color(nsColor: .windowBackgroundColor), in: NotchGlass.tileShape)
        } else if #available(macOS 26.0, *) {
            content.glassEffect(.regular, in: NotchGlass.tileShape)
        } else {
            content.background(.ultraThinMaterial, in: NotchGlass.tileShape)
        }
    }
}

struct WidgetGlassGroup<Content: View>: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @ViewBuilder var content: () -> Content

    @ViewBuilder
    var body: some View {
        if reduceTransparency {
            content()
        } else if #available(macOS 26.0, *) {
            // Spacing matches the 8pt tile gap so neighboring glass can blend at the edges.
            GlassEffectContainer(spacing: NotchLayout.spacing) {
                content()
            }
        } else {
            content()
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
                    corners: .concentric(minimum: NotchLayout.innerRadius),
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

extension View {
    func widgetGlass() -> some View {
        modifier(WidgetGlassBackground())
    }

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
}
