import SwiftUI

/// The slider. Spans one local day; dragging it moves every city's time in step.
struct TimeScrubberView: View {
    let state: AppState
    @FocusState private var isFocused: Bool

    /// Routes drags through `setScrub`, which does the snapping and is the only thing
    /// that drops the widget out of live mode.
    private var scrub: Binding<Double> {
        Binding(
            get: { state.scrubMinutes },
            set: { state.setScrub($0) }
        )
    }

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 5) {
                if state.isLive {
                    Text("Now")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Color.accentColor.opacity(0.85)))
                }

                Text(Formatters.label(forMinutesSinceMidnight: state.scrubMinutes))
                    .font(.system(size: 12, weight: .semibold))
                    .monospacedDigit()

                Text("your time")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)

                Spacer()

                // Hidden rather than removed while live, so the row doesn't reflow the
                // moment you start dragging.
                Button("Back to now", action: state.resetToNow)
                    .buttonStyle(.plain)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .disabled(state.isLive)
                    .opacity(state.isLive ? 0 : 1)
            }

            // Continuous, not `step:` — a stepped macOS slider draws a tick per step, and
            // even 24 of them reads as noise at this width. `setScrub` snaps instead.
            Slider(value: scrub, in: 0...(24 * 60))
                .controlSize(.small)
                .focused($isFocused)
                .onKeyPress(.leftArrow) { state.nudge(bySteps: -1); return .handled }
                .onKeyPress(.rightArrow) { state.nudge(bySteps: 1); return .handled }

            // Even spread with the first label flush left and the last flush right.
            // Indexed ids because "12 AM" appears at both ends of the day.
            HStack(spacing: 0) {
                ForEach(Array(Self.tickLabels.enumerated()), id: \.offset) { index, label in
                    Text(label)
                        .font(.system(size: 8))
                        .foregroundStyle(.tertiary)
                    if index < Self.tickLabels.count - 1 {
                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private static let tickLabels = ["12 AM", "6 AM", "12 PM", "6 PM", "12 AM"]
}
