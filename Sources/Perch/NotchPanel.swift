import AppKit
import SwiftUI

/// Notch rectangle in global screen coordinates (origin at the bottom left).
struct NotchGeometry {
    let screen: NSScreen
    let notchRect: NSRect

    static func resolve() -> NotchGeometry? {
        let screens = NSScreen.screens
        guard let screen = screens.first(where: { $0.hardwareNotchRect != nil })
                ?? NSScreen.main
                ?? screens.first else {
            return nil
        }
        var rect = screen.hardwareNotchRect ?? screen.fallbackNotchRect
        // Keep the idle window inside the menu bar. A taller rect hangs a black box into the windows below.
        let menuHeight = screen.menuBarHeight
        rect.size.height = menuHeight
        rect.origin.y = screen.frame.maxY - menuHeight
        guard rect.width > 1, rect.height > 1 else { return nil }
        return NotchGeometry(screen: screen, notchRect: rect)
    }
}

private extension NSScreen {
    /// Area between `auxiliaryTopLeftArea` and `auxiliaryTopRightArea`. Nil when this display has no notch.
    var hardwareNotchRect: NSRect? {
        guard let left = auxiliaryTopLeftArea, let right = auxiliaryTopRightArea else { return nil }
        let width = right.minX - left.maxX
        var height = max(left.height, right.height)
        if height < 1 {
            height = safeAreaInsets.top
        }
        guard width > 1, height > 1 else { return nil }
        // These rects are in global screen coordinates. If a display reports them
        // screen-local, shift by the screen origin and use that when it lands on-screen.
        let rect = NSRect(x: left.maxX, y: left.minY, width: width, height: height)
        if frame.intersects(rect) { return rect }
        let shifted = rect.offsetBy(dx: frame.minX, dy: frame.minY)
        return frame.intersects(shifted) ? shifted : nil
    }

    /// Menu bar band at the top of this display. The idle panel must stay inside it.
    var menuBarHeight: CGFloat {
        let visible = frame.maxY - visibleFrame.maxY
        let safe = safeAreaInsets.top
        let height = max(visible, safe)
        return height > 1 ? height : 32
    }

    /// Centered stand-in so the panel can be tried on displays that have no notch.
    var fallbackNotchRect: NSRect {
        let width: CGFloat = 184
        let height: CGFloat = 32
        return NSRect(
            x: frame.midX - width / 2,
            y: frame.maxY - height,
            width: width,
            height: height
        )
    }
}

final class NotchPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        isMovable = false
        isReleasedWhenClosed = false
        isExcludedFromWindowsMenu = true
        animationBehavior = .none
        ignoresMouseEvents = true
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 2)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        appearance = NSAppearance(named: .darkAqua)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// AppKit otherwise pushes the frame down out of the menu bar.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }

    func install<Content: View>(rootView: Content) {
        let hosting = NSHostingView(rootView: rootView)
        hosting.translatesAutoresizingMaskIntoConstraints = false
        hosting.sizingOptions = []
        hosting.wantsLayer = true
        hosting.layer?.isOpaque = false
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        hosting.setContentHuggingPriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        hosting.setContentHuggingPriority(NSLayoutConstraint.Priority(1), for: .vertical)
        hosting.setContentCompressionResistancePriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        hosting.setContentCompressionResistancePriority(NSLayoutConstraint.Priority(1), for: .vertical)

        if contentView == nil {
            contentView = NotchContentView(frame: NSRect(origin: .zero, size: frame.size))
        }
        guard let content = contentView else { return }
        content.wantsLayer = true
        content.layer?.backgroundColor = NSColor.clear.cgColor
        content.addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            hosting.topAnchor.constraint(equalTo: content.topAnchor),
            hosting.bottomAnchor.constraint(equalTo: content.bottomAnchor)
        ])
    }

    /// Height of the menu bar band at the top of the open panel. Clicks there go to the menu bar.
    var menuBarPassthroughHeight: CGFloat = 0 {
        didSet { (contentView as? NotchContentView)?.menuBarPassthroughHeight = menuBarPassthroughHeight }
    }
}

/// The open panel covers the menu bar. Hits in that top band fall through to the buttons underneath.
private final class NotchContentView: NSView {
    var menuBarPassthroughHeight: CGFloat = 0

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        if menuBarPassthroughHeight > 0, local.y >= bounds.height - menuBarPassthroughHeight {
            return nil
        }
        return super.hitTest(point)
    }
}
