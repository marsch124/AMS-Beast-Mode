import Foundation
import BeastCore
#if canImport(ActivityKit) && os(iOS)
import ActivityKit
#endif

/// The running clock on the iPhone's Lock Screen. On the Mac and under screen tests it does nothing.
/// It may stay silent when the owner has switched it off: the clock in the app is the real thing.
@MainActor
enum LockScreenClock {
    /// Shows the clock, or brings it up to date. A finished run takes it away.
    static func show(_ run: ActiveRun) {
        #if canImport(ActivityKit) && os(iOS)
        guard !underTest else { return }
        guard !run.isFinished, let task = run.current else { end(); return }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let state = BeastActivityAttributes.ContentState(taskName: task.name, taskNumber: run.index + 1, stepEnd: run.stepEnd,
                                                         remainingWhenPaused: run.remaining(Date()), nextName: run.next?.name)
        let content = ActivityContent(state: state, staleDate: nil)
        let fixed = BeastActivityAttributes(listName: run.listName, paint: run.paint, taskCount: run.steps.count)
        // One step after the other, so a late answer never overtakes a newer one.
        queue { 
            let all = Activity<BeastActivityAttributes>.activities
            if let live = all.first(where: { same($0.attributes, fixed) && $0.activityState == .active }) {
                await live.update(content)
                for other in all where other.id != live.id { await other.end(nil, dismissalPolicy: .immediate) }
            } else {
                // A clock left over from another run goes first.
                for old in all { await old.end(nil, dismissalPolicy: .immediate) }
                _ = try? Activity.request(attributes: fixed, content: content, pushType: nil)
            }
        }
        #endif
    }

    /// Takes the clock away at once.
    static func end() {
        #if canImport(ActivityKit) && os(iOS)
        guard !underTest else { return }
        queue {
            for activity in Activity<BeastActivityAttributes>.activities { await activity.end(nil, dismissalPolicy: .immediate) }
        }
        #endif
    }

    #if canImport(ActivityKit) && os(iOS)
    private static var underTest: Bool { ProcessInfo.processInfo.arguments.contains("-uiTesting") }
    private static var last: Task<Void, Never>?

    private static func queue(_ work: @escaping @MainActor () async -> Void) {
        let before = last
        last = Task { @MainActor in
            await before?.value
            await work()
        }
    }

    private static func same(_ a: BeastActivityAttributes, _ b: BeastActivityAttributes) -> Bool {
        a.listName == b.listName && a.paint == b.paint && a.taskCount == b.taskCount
    }
    #endif
}
