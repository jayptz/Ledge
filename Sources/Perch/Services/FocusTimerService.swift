import AppKit
import Combine
import Foundation
import UserNotifications

enum FocusPhase: Equatable {
    case work
    case rest

    var title: String {
        switch self {
        case .work: return "Focus"
        case .rest: return "Break"
        }
    }

    var duration: TimeInterval {
        switch self {
        case .work: return TimeInterval(Config.focusWorkMinutes * 60)
        case .rest: return TimeInterval(Config.focusBreakMinutes * 60)
        }
    }
}

final class FocusTimerService: ObservableObject {
    @Published private(set) var phase: FocusPhase = .work
    @Published private(set) var remaining: TimeInterval = FocusPhase.work.duration
    @Published private(set) var isRunning = false

    var showsCollapsedCountdown: Bool {
        Config.showFocusCountdownInNotch && isRunning
    }

    var countdownText: String {
        let total = max(0, Int(remaining.rounded(.up)))
        let minutes = total / 60
        let seconds = total % 60
        return String(format: "%d:%02d", minutes, seconds)
    }

    private var endsAt: Date?
    private var timer: Timer?
    private var askedForNotifications = false

    func start() {
        dispatchPrecondition(condition: .onQueue(.main))
        requestNotificationsIfNeeded()
        if remaining <= 0 {
            remaining = phase.duration
        }
        endsAt = Date().addingTimeInterval(remaining)
        isRunning = true
        startTicking()
    }

    func pause() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard isRunning else { return }
        tick()
        isRunning = false
        endsAt = nil
        stopTicking()
    }

    func reset() {
        dispatchPrecondition(condition: .onQueue(.main))
        isRunning = false
        endsAt = nil
        phase = .work
        remaining = phase.duration
        stopTicking()
    }

    func toggle() {
        if isRunning {
            pause()
        } else {
            start()
        }
    }

    private func startTicking() {
        stopTicking()
        let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            self?.tick()
        }
        timer.tolerance = 0.05
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func stopTicking() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard isRunning, let endsAt else { return }
        let next = max(0, endsAt.timeIntervalSinceNow)
        if next != remaining {
            remaining = next
        }
        if next <= 0 {
            finishSession()
        }
    }

    private func finishSession() {
        let finished = phase
        phase = finished == .work ? .rest : .work
        remaining = phase.duration
        endsAt = Date().addingTimeInterval(remaining)
        announce(finished: finished)
    }

    private func announce(finished: FocusPhase) {
        NSSound(named: NSSound.Name("Glass"))?.play()

        let content = UNMutableNotificationContent()
        content.title = finished == .work ? "Focus session done" : "Break is over"
        content.body = finished == .work ? "Time for a \(Config.focusBreakMinutes)-minute break." : "Ready for another focus session."
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: "perch.focus.\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }

    private func requestNotificationsIfNeeded() {
        guard !askedForNotifications else { return }
        askedForNotifications = true
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }
}
