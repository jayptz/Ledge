import AppKit
import SwiftUI

/// The macOS 27 SDK turns `@State` into a macro. Command Line Tools do not ship
/// the SwiftUIMacros plugin, so this alias keeps the property-wrapper form.
typealias PerchState<Value> = SwiftUI.State<Value>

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

/// Desktop-sampling glass for a floating panel.
/// SwiftUI `.glassEffect()` only lenses content already inside the same window, so on this
/// borderless panel it falls back to a flat dark plate. `NSGlassEffectView` samples the desktop.
struct GlassPlate<Content: View>: View {
    var cornerRadius: CGFloat = NotchLayout.tileRadius
    /// Small tiles use a dark tint so text behind the panel cannot show through. The music card leaves this nil.
    var tint: NSColor? = nil
    @ViewBuilder var content: () -> Content
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        GlassPlateHost(
            cornerRadius: cornerRadius,
            tint: tint,
            reduceTransparency: reduceTransparency,
            content: content()
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct WidgetGlassGroup<Content: View>: View {
    var isVisible: Bool = true
    @ViewBuilder var content: () -> Content
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        GlassGroupHost(
            spacing: NotchLayout.spacing + 4,
            reduceTransparency: reduceTransparency,
            isVisible: isVisible,
            content: content()
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct GlassPlateHost<Content: View>: NSViewRepresentable {
    var cornerRadius: CGFloat
    var tint: NSColor?
    var reduceTransparency: Bool
    var content: Content

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> PlateHostView {
        let host = PlateHostView()
        context.coordinator.install(on: host, content: content, cornerRadius: cornerRadius, tint: tint, reduceTransparency: reduceTransparency)
        return host
    }

    func updateNSView(_ host: PlateHostView, context: Context) {
        context.coordinator.update(host: host, content: content, cornerRadius: cornerRadius, tint: tint, reduceTransparency: reduceTransparency)
    }

    final class Coordinator {
        private var hosting: NSHostingView<Content>?
        private var mode: Mode?

        func install(on host: PlateHostView, content: Content, cornerRadius: CGFloat, tint: NSColor?, reduceTransparency: Bool) {
            let hosting = NSHostingView(rootView: content)
            hosting.sizingOptions = []
            hosting.translatesAutoresizingMaskIntoConstraints = true
            hosting.autoresizingMask = [.width, .height]
            Self.clearBackground(hosting)
            self.hosting = hosting
            rebuild(host: host, hosting: hosting, cornerRadius: cornerRadius, tint: tint, reduceTransparency: reduceTransparency)
        }

        func update(host: PlateHostView, content: Content, cornerRadius: CGFloat, tint: NSColor?, reduceTransparency: Bool) {
            hosting?.rootView = content
            let next = Mode(cornerRadius: cornerRadius, tinted: tint != nil, reduceTransparency: reduceTransparency)
            if mode != next, let hosting {
                rebuild(host: host, hosting: hosting, cornerRadius: cornerRadius, tint: tint, reduceTransparency: reduceTransparency)
            }
        }

        private func rebuild(host: PlateHostView, hosting: NSHostingView<Content>, cornerRadius: CGFloat, tint: NSColor?, reduceTransparency: Bool) {
            mode = Mode(cornerRadius: cornerRadius, tinted: tint != nil, reduceTransparency: reduceTransparency)
            host.subviews.forEach { $0.removeFromSuperview() }
            hosting.removeFromSuperview()

            let effect = makeEffect(cornerRadius: cornerRadius, tint: tint, reduceTransparency: reduceTransparency)
            effect.frame = host.bounds
            effect.autoresizingMask = [.width, .height]
            host.addSubview(effect)
            host.effectView = effect

            if #available(macOS 26.0, *), let glass = effect as? NSGlassEffectView, !reduceTransparency {
                glass.contentView = hosting
                hosting.frame = glass.bounds
                hosting.autoresizingMask = [.width, .height]
            } else {
                hosting.frame = effect.bounds
                effect.addSubview(hosting)
            }
            host.hostingView = hosting
        }

        private func makeEffect(cornerRadius: CGFloat, tint: NSColor?, reduceTransparency: Bool) -> NSView {
            if reduceTransparency {
                let solid = NSView()
                solid.wantsLayer = true
                solid.layer?.backgroundColor = (tint == nil ? NSColor.windowBackgroundColor : NSColor.black).cgColor
                solid.layer?.cornerRadius = cornerRadius
                solid.layer?.cornerCurve = .continuous
                solid.layer?.masksToBounds = true
                return solid
            }
            if #available(macOS 26.0, *) {
                let glass = NSGlassEffectView()
                glass.cornerRadius = cornerRadius
                glass.style = .regular
                glass.tintColor = tint
                return glass
            }
            let effect = NSVisualEffectView()
            effect.material = .hudWindow
            effect.blendingMode = .behindWindow
            effect.state = .active
            effect.wantsLayer = true
            effect.layer?.cornerRadius = cornerRadius
            effect.layer?.cornerCurve = .continuous
            effect.layer?.masksToBounds = true
            if let tint {
                let dim = CALayer()
                dim.backgroundColor = tint.cgColor
                dim.frame = effect.bounds
                dim.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
                effect.layer?.addSublayer(dim)
            }
            return effect
        }

        private static func clearBackground(_ view: NSView) {
            view.wantsLayer = true
            view.layer?.isOpaque = false
            view.layer?.backgroundColor = NSColor.clear.cgColor
        }
    }

    private struct Mode: Equatable {
        var cornerRadius: CGFloat
        var tinted: Bool
        var reduceTransparency: Bool
    }
}

private final class PlateHostView: NSView {
    var effectView: NSView?
    var hostingView: NSView?

    override var isOpaque: Bool { false }

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric)
    }

    override func layout() {
        super.layout()
        effectView?.frame = bounds
        // NSGlassEffectView does not always resize its content view with the tile.
        hostingView?.frame = effectView?.bounds ?? bounds
    }
}

private struct GlassGroupHost<Content: View>: NSViewRepresentable {
    var spacing: CGFloat
    var reduceTransparency: Bool
    var isVisible: Bool
    var content: Content

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> GroupHostView {
        let host = GroupHostView()
        context.coordinator.install(on: host, content: content, spacing: spacing, reduceTransparency: reduceTransparency)
        host.isHidden = !isVisible
        return host
    }

    func updateNSView(_ host: GroupHostView, context: Context) {
        context.coordinator.update(host: host, content: content, spacing: spacing, reduceTransparency: reduceTransparency)
        host.isHidden = !isVisible
    }

    final class Coordinator {
        private var hosting: NSHostingView<Content>?
        private var usedContainer = false

        func install(on host: GroupHostView, content: Content, spacing: CGFloat, reduceTransparency: Bool) {
            let hosting = NSHostingView(rootView: content)
            hosting.sizingOptions = []
            hosting.autoresizingMask = [.width, .height]
            hosting.wantsLayer = true
            hosting.layer?.isOpaque = false
            hosting.layer?.backgroundColor = NSColor.clear.cgColor
            self.hosting = hosting
            rebuild(host: host, hosting: hosting, spacing: spacing, reduceTransparency: reduceTransparency)
        }

        func update(host: GroupHostView, content: Content, spacing: CGFloat, reduceTransparency: Bool) {
            hosting?.rootView = content
            let wantsContainer = !reduceTransparency && Self.supportsGlassContainer
            if wantsContainer != usedContainer, let hosting {
                rebuild(host: host, hosting: hosting, spacing: spacing, reduceTransparency: reduceTransparency)
            } else if #available(macOS 26.0, *), let container = host.containerView as? NSGlassEffectContainerView {
                container.spacing = spacing
            }
        }

        private func rebuild(host: GroupHostView, hosting: NSHostingView<Content>, spacing: CGFloat, reduceTransparency: Bool) {
            host.subviews.forEach { $0.removeFromSuperview() }
            hosting.removeFromSuperview()
            usedContainer = !reduceTransparency && Self.supportsGlassContainer

            if #available(macOS 26.0, *), usedContainer {
                let container = NSGlassEffectContainerView()
                container.spacing = spacing
                container.frame = host.bounds
                container.autoresizingMask = [.width, .height]
                container.contentView = hosting
                hosting.frame = container.bounds
                hosting.autoresizingMask = [.width, .height]
                host.addSubview(container)
                host.containerView = container
                host.hostingView = hosting
            } else {
                hosting.frame = host.bounds
                host.addSubview(hosting)
                host.containerView = hosting
                host.hostingView = hosting
            }
        }

        private static var supportsGlassContainer: Bool {
            if #available(macOS 26.0, *) { return true }
            return false
        }
    }
}

private final class GroupHostView: NSView {
    var containerView: NSView?
    var hostingView: NSView?

    override var isOpaque: Bool { false }

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric)
    }

    override func layout() {
        super.layout()
        containerView?.frame = bounds
        // The glass container does not always keep its content view the same size as the panel.
        hostingView?.frame = containerView?.bounds ?? bounds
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
}
