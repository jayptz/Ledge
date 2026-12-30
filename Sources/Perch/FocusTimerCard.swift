import SwiftUI

struct FocusTimerCard: View {
    @ObservedObject var service: FocusTimerService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @PerchState private var bounce = 0

    var body: some View {
        WidgetChrome(title: service.phase.title, accessibilityLabel: accessibilityText) {
            VStack(alignment: .leading, spacing: 8) {
                Text(service.countdownText)
                    .font(.system(.title, design: .rounded).weight(.semibold))
                    .perchNumeric()
                    .foregroundStyle(Color.accentColor)
                    .animation(PerchMotion.animation(reduceMotion: reduceMotion), value: service.countdownText)

                HStack(spacing: 8) {
                    Button {
                        bounce += 1
                        service.toggle()
                    } label: {
                        Image(systemName: service.isRunning ? "pause.fill" : "play.fill")
                            .symbolEffect(.bounce, value: reduceMotion ? 0 : bounce)
                    }
                    .perchGlassButton()
                    .accessibilityLabel(service.isRunning ? "Pause" : "Start")

                    Button {
                        bounce += 1
                        service.reset()
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                    }
                    .perchGlassButton()
                    .accessibilityLabel("Reset")
                }
                .font(.caption.weight(.semibold))
            }
        }
    }

    private var accessibilityText: String {
        let state = service.isRunning ? "running" : "paused"
        return "\(service.phase.title) timer, \(service.countdownText), \(state)"
    }
}
