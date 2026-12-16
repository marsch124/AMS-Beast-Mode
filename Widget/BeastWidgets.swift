import ActivityKit
import SwiftUI
import WidgetKit

/// The iPhone's Lock Screen clock of a running Beast Mode (and the same in the Dynamic Island).
@main
struct BeastWidgets: WidgetBundle {
    var body: some Widget { BeastClockActivity() }
}

struct BeastClockActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: BeastActivityAttributes.self) { context in
            let paint = Paint.of(context.attributes.paint)
            LockScreenClockView(fixed: context.attributes, state: context.state)
                .activityBackgroundTint(paint.fill)
                .activitySystemActionForegroundColor(paint.ink)
        } dynamicIsland: { context in
            let paint = Paint.of(context.attributes.paint)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    BeastMarkView(color: paint.fill).frame(width: 30, height: 30)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Countdown(state: context.state, size: 28).foregroundStyle(Look.ivory)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.taskName).font(Look.heavy(20)).foregroundStyle(Look.ivory).lineLimit(1).minimumScaleFactor(0.7)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(taskLine(context.attributes, context.state))
                        Spacer(minLength: 8)
                        if let next = context.state.nextName { Text("Next: \(next)").lineLimit(1) }
                    }
                    .font(.caption.weight(.semibold)).foregroundStyle(Look.ivory.opacity(0.8))
                }
            } compactLeading: {
                BeastMarkView(color: paint.fill).frame(width: 20, height: 20)
            } compactTrailing: {
                Countdown(state: context.state, size: 15, short: true).foregroundStyle(Look.ivory).frame(maxWidth: 48)
            } minimal: {
                BeastMarkView(color: paint.fill).frame(width: 18, height: 18)
            }
            .keylineTint(paint.fill)
        }
    }
}

/// "TASK 3 OF 6"
private func taskLine(_ fixed: BeastActivityAttributes, _ state: BeastActivityAttributes.ContentState) -> String {
    "TASK \(state.taskNumber) OF \(fixed.taskCount)"
}

/// The Lock Screen card: the list's colour, the task, its clock, and what comes next.
private struct LockScreenClockView: View {
    let fixed: BeastActivityAttributes
    let state: BeastActivityAttributes.ContentState

    var body: some View {
        let paint = Paint.of(fixed.paint)
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                Text(taskLine(fixed, state)).font(.caption.weight(.heavy)).tracking(0.8).opacity(0.85)
                Text(state.taskName).font(Look.heavy(24)).lineLimit(1).minimumScaleFactor(0.6)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Countdown(state: state, size: 40)
                    if state.stepEnd == nil { Text("Paused").font(.subheadline.weight(.heavy)) }
                }
                if let next = state.nextName {
                    Text("Next: \(next)").font(.footnote.weight(.semibold)).lineLimit(1).opacity(0.85)
                }
            }
            Spacer(minLength: 0)
            BeastMarkView(color: paint.ink).frame(width: 30, height: 30)
        }
        .foregroundStyle(paint.ink)
        .padding(.horizontal, 14).padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }
}

/// The clock: counts down by itself while the task runs; fixed words while paused or once the time is up.
private struct Countdown: View {
    let state: BeastActivityAttributes.ContentState
    let size: CGFloat
    /// In the narrow Dynamic Island there is no room for words.
    var short = false

    var body: some View {
        Group {
            if let end = state.stepEnd {
                let now = Date()
                if end > now {
                    Text(timerInterval: now...end, countsDown: true).multilineTextAlignment(short ? .trailing : .leading)
                } else {
                    Text(short ? "00:00" : "Time is up")
                }
            } else if state.remainingWhenPaused < 0 {
                Text(short ? "00:00" : "Time is up")
            } else {
                Text(clock(state.remainingWhenPaused))
            }
        }
        .font(Look.heavy(size)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
    }

    /// "07:42", or "1:02:05" over an hour.
    private func clock(_ seconds: Int) -> String {
        let s = max(seconds, 0)
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60) : String(format: "%02d:%02d", s / 60, s % 60)
    }
}
