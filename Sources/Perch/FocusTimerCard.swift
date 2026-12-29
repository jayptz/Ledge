import SwiftUI

struct FocusTimerCard: View {
    @ObservedObject var service: FocusTimerService

    var body: some View {
        WidgetChrome(title: service.phase.title) {
            VStack(alignment: .leading, spacing: 8) {
                Text(service.countdownText)
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)

                HStack(spacing: 8) {
                    Button(service.isRunning ? "Pause" : "Start") {
                        service.toggle()
                    }
                    Button("Reset") {
                        service.reset()
                    }
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(0.88))
            }
        }
    }
}
