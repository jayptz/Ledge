import SwiftUI

struct FocusTimerCard: View {
    @ObservedObject var service: FocusTimerService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @PerchState private var bounce = 0

    var body: some View {
        SmallTile(label: "Focus", symbol: "timer", accessibilityLabel: accessibilityText) {
            TileValue(text: service.countdownText)
                .foregroundStyle(Color.accentColor)
                .animation(PerchMotion.animation(reduceMotion: reduceMotion), value: service.countdownText)
        } detail: {
            HStack(spacing: 6) {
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
            .controlSize(.mini)
        }
    }

    private var accessibilityText: String {
        let state = service.isRunning ? "running" : "paused"
        return "\(service.phase.title) timer, \(service.countdownText), \(state)"
    }
}
