import SwiftUI
import BeastCore

/// The Beast Mode that is running on this device, and the one that just ended.
/// Kept in this device's settings after every change, so it is still there when the app was closed.
@MainActor
final class RunCenter: ObservableObject {
    @Published private(set) var run: ActiveRun?
    /// The run that just ended; its summary is on screen until the owner closes it.
    @Published var finished: RunRecord?
    /// Is the running clock on screen (or is the owner looking at the lists)?
    @Published var showing = false

    private let store: Store
    private static let key = "activeRun"

    init(store: Store) {
        self.store = store
        if let raw = store.defaults.data(forKey: Self.key), let saved = try? JSONDecoder().decode(ActiveRun.self, from: raw), !saved.isFinished {
            run = saved
            showing = true
        }
        if store.isTestRun, ProcessInfo.processInfo.arguments.contains("-running"), let list = store.lists.first {
            // Pictures and tests: the first list, 2 min 18 s into its third task.
            var r = ActiveRun(list: list, now: Date().addingTimeInterval(-600))
            r.finishStep(.done, now: Date().addingTimeInterval(-420)); r.finishStep(.done, now: Date().addingTimeInterval(-138))
            run = r; showing = true
        }
        // Pictures and tests: the summary of the newest finished Beast Mode.
        if store.isTestRun, ProcessInfo.processInfo.arguments.contains("-summary") { finished = store.runs.first }
    }

    func start(_ list: BeastList) {
        guard !list.tasks.isEmpty else { store.say("Add a task first."); return }
        if let r = run, !r.isFinished { store.say("\(r.listName) is still running."); showing = true; return }
        SoundDesk.shared.wake()   // 0.7 review: a call's lost "it is over" must not keep the new run silent (before the run, so the loop starts once)
        run = ActiveRun(list: list, now: Date())
        showing = true
        changed()
        Shout.shared.taskStarted(run?.current?.name ?? "")
        if let r = run { RunListeners.all.forEach { $0.runStarted(r) } }
    }

    func done() { step(.done) }
    /// Hard mode (0.7): no Skip.
    func skip() { if run?.isHard == true { return }; step(.skipped) }

    private func step(_ outcome: TaskResult.Outcome) {
        guard var r = run else { return }
        r.finishStep(outcome, now: Date())
        run = r
        if r.isFinished { end(completed: true); Shout.shared.listDone() } else {
            changed(); Shout.shared.taskStarted(run?.current?.name ?? "")
            RunListeners.all.forEach { $0.stepStarted(r, after: outcome) }
        }
    }

    func pauseOrResume() {
        guard var r = run else { return }
        if r.isPaused { r.resume(Date()) } else { r.pause(Date()) }
        run = r
        changed()
        RunListeners.all.forEach { $0.runChanged(r) }
    }

    func addMinute() {
        guard var r = run else { return }
        r.addMinutes(1)
        run = r
        changed()
        RunListeners.all.forEach { $0.runChanged(r) }
    }

    /// Ends it now: the tasks left count as skipped, and what was done is kept.
    /// 0.6.2: from the End question the front page comes straight back, no summary (still kept in the log).
    func stop(showSummary: Bool = true) {
        guard var r = run else { return }
        while !r.isFinished { r.finishStep(.skipped, now: Date()) }
        run = r
        end(completed: false)
        if !showSummary { finished = nil }
    }

    private func end(completed: Bool) {
        Shout.shared.stop()
        guard let r = run else { return }
        let record = r.record(endedAt: Date())
        store.add(record)
        finished = record
        run = nil
        showing = false
        changed()
        RunListeners.all.forEach { $0.runEnded(record, completed: completed) }
    }

    /// After every change: keep it, re-plan the "time is up" alarm, refresh the Lock Screen clock.
    private func changed() {
        if let r = run, let raw = try? JSONEncoder().encode(r) { store.defaults.set(raw, forKey: Self.key) } else { store.defaults.removeObject(forKey: Self.key) }
        replan()
        if let r = run { LockScreenClock.show(r) } else { LockScreenClock.end() }
    }

    /// Reminders for the lists, plus the alarm of the task that is on.
    func replan() { Reminders.shared.plan(lists: store.lists, run: run) }
}
