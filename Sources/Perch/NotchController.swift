import AppKit
import Combine
import QuartzCore

final class NotchModel: ObservableObject {
    @Published var isOpen = false
    @Published var notchSize = CGSize(width: 184, height: 32)
    @Published var openSize = CGSize(width: 660, height: 164)
    @Published var collapsedEarWidth: CGFloat = 0
}

final class NotchController {
    let model = NotchModel()
    let battery = BatteryService()
    let stats = SystemStatsService()
    let weather = WeatherService()
    let music = MusicService()
    let lyrics = LyricsService()
    let focus = FocusTimerService()
    private var lyricsFollow: AnyCancellable?
    private var focusWatch: AnyCancellable?

    private let panel: NotchPanel
    private var geometry: NotchGeometry?
    private var timer: Timer?
    private var openItem: DispatchWorkItem?
    private var closeItem: DispatchWorkItem?
    private var screenObserver: NSObjectProtocol?
    private var spaceObserver: NSObjectProtocol?
    private var mouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var started = false

    private let openDelay: TimeInterval = 0.15
    private let closeDelay: TimeInterval = 0.30
    private let pollInterval: TimeInterval = 1.0 / 30.0

    init() {
        let geometry = NotchGeometry.resolve()
        self.geometry = geometry
        let notch = geometry?.notchRect ?? NSRect(x: 0, y: 0, width: 184, height: 32)
        model.notchSize = notch.size
        model.openSize = Self.openSize(for: notch.size)
        panel = NotchPanel(contentRect: notch)
        panel.install(rootView: NotchView(
            model: model,
            battery: battery,
            stats: stats,
            weather: weather,
            music: music,
            lyrics: lyrics,
            focus: focus
        ))
        lyricsFollow = music.$nowPlaying
            .receive(on: DispatchQueue.main)
            .sink { [weak self] track in
                self?.lyrics.follow(track)
            }
        focusWatch = focus.$isRunning
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    self?.refreshCollapsedChrome()
                }
            }
    }

    func start() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard !started else { return }
        started = true
        applyGeometry(animated: false)
        panel.orderFrontRegardless()

        let timer = Timer(timeInterval: pollInterval, repeats: true) { [weak self] _ in
            self?.pollCursor()
        }
        timer.tolerance = pollInterval * 0.25
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.applyGeometry(animated: false)
            self?.panel.orderFrontRegardless()
        }
        spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.panel.orderFrontRegardless()
        }
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] _ in
            self?.updateClickThrough()
        }
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] event in
            self?.updateClickThrough()
            return event
        }
    }

    deinit {
        timer?.invalidate()
        openItem?.cancel()
        closeItem?.cancel()
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
        if let spaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(spaceObserver)
        }
        if let mouseMonitor {
            NSEvent.removeMonitor(mouseMonitor)
        }
        if let localMouseMonitor {
            NSEvent.removeMonitor(localMouseMonitor)
        }
    }

    private func pollCursor() {
        updateClickThrough()
        if hoverRect.contains(NSEvent.mouseLocation) {
            scheduleOpen()
        } else {
            scheduleClose()
        }
    }

    /// While the panel is open it covers the menu bar. Let those clicks through to the buttons underneath.
    private func updateClickThrough() {
        panel.menuBarPassthroughHeight = model.isOpen ? model.notchSize.height : 0
        guard model.isOpen else {
            panel.ignoresMouseEvents = true
            return
        }
        panel.ignoresMouseEvents = menuBarBand.contains(NSEvent.mouseLocation)
    }

    private var menuBarBand: NSRect {
        let frame = panel.frame
        let height = model.notchSize.height
        return NSRect(x: frame.minX, y: frame.maxY - height, width: frame.width, height: height + 2)
    }

    private func scheduleOpen() {
        cancelClose()
        guard !model.isOpen, openItem == nil else { return }
        let item = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.openItem = nil
            self.setOpen(true)
        }
        openItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + openDelay, execute: item)
    }

    private func scheduleClose() {
        cancelOpen()
        guard model.isOpen, closeItem == nil else { return }
        let item = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.closeItem = nil
            self.setOpen(false)
        }
        closeItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + closeDelay, execute: item)
    }

    private func cancelOpen() {
        openItem?.cancel()
        openItem = nil
    }

    private func cancelClose() {
        closeItem?.cancel()
        closeItem = nil
    }

    private func setOpen(_ open: Bool) {
        guard model.isOpen != open else { return }
        if open {
            battery.setMonitoring(true)
            stats.setMonitoring(true)
            weather.setMonitoring(true)
            lyrics.setMonitoring(true)
            music.setMonitoring(true)
            lyrics.follow(music.nowPlaying)
        }
        model.isOpen = open
        updateClickThrough()
        refreshCollapsedChrome()
        if open {
            panel.orderFrontRegardless()
        } else {
            battery.setMonitoring(false)
            stats.setMonitoring(false)
            weather.setMonitoring(false)
            music.setMonitoring(false)
            lyrics.setMonitoring(false)
        }
        animate(to: frame(open: open))
    }

    private func applyGeometry(animated: Bool) {
        guard let geometry = NotchGeometry.resolve() else { return }
        self.geometry = geometry
        model.notchSize = geometry.notchRect.size
        model.openSize = Self.openSize(for: geometry.notchRect.size)
        let next = frame(open: model.isOpen)
        if animated {
            animate(to: next)
        } else {
            panel.setFrame(next, display: true, animate: false)
        }
    }

    private func refreshCollapsedChrome() {
        let ear: CGFloat = (!model.isOpen && focus.showsCollapsedCountdown) ? NotchLayout.timerEarWidth : 0
        if model.collapsedEarWidth != ear {
            model.collapsedEarWidth = ear
        }
        guard !model.isOpen else { return }
        let next = frame(open: false)
        if panel.frame != next {
            animate(to: next)
        }
    }

    private func frame(open: Bool) -> NSRect {
        let anchor = geometry?.notchRect ?? panel.frame
        let top = geometry?.screen.frame.maxY ?? anchor.maxY
        if !open {
            let ear = model.collapsedEarWidth
            return NSRect(
                x: anchor.minX,
                y: top - anchor.height,
                width: anchor.width + ear,
                height: anchor.height
            )
        }

        let size = model.openSize
        var rect = NSRect(
            x: anchor.midX - size.width / 2,
            y: top - size.height,
            width: size.width,
            height: size.height
        )
        // Keep the closed frame on the hardware notch. Only the wider open panel is nudged on-screen.
        if let screen = geometry?.screen.frame {
            if rect.maxX > screen.maxX - 4 {
                rect.origin.x = screen.maxX - 4 - rect.width
            }
            if rect.minX < screen.minX + 4 {
                rect.origin.x = screen.minX + 4
            }
        }
        return rect
    }

    private func animate(to rect: NSRect) {
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let open = model.isOpen
        NSAnimationContext.runAnimationGroup { context in
            context.duration = reduceMotion ? 0.18 : (open ? 0.42 : 0.32)
            context.timingFunction = reduceMotion
                ? CAMediaTimingFunction(name: .easeInEaseOut)
                : CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.25, 1)
            panel.animator().setFrame(rect, display: true)
        } completionHandler: { [weak self] in
            guard let self, self.model.isOpen == open else { return }
            self.panel.setFrame(rect, display: true)
        }
    }

    private static func openSize(for notch: CGSize) -> CGSize {
        NotchLayout.openSize(for: notch)
    }

    private var hoverRect: NSRect {
        if model.isOpen {
            return panel.frame.insetBy(dx: -16, dy: -20)
        }
        var rect = geometry?.notchRect ?? panel.frame
        rect.origin.x -= 6
        rect.size.width += 12 + model.collapsedEarWidth
        rect.origin.y -= 10
        rect.size.height += 10
        return rect
    }
}
