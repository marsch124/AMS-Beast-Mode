import Foundation
import BeastCore

/// 0.7 (pick 12): the voice says "Halfway." and "One minute left." while a task runs (`CallOutRule` says when).
/// Same voice as the shout (`Shout.say`); it never cuts a shout off — it waits until the voice is done, and drops
/// the call-out when that is more than 10 seconds late. Only with Settings › Call-outs on; never in test runs.
/// It works while the app is in front, and with the screen dark only while a background sound keeps the app awake.
@MainActor
final class CallOuts: RunListener {
    static let shared = CallOuts()
    private init() {}

    private var timer: Timer?
    private var said: Set<CallOut> = []
    private var waiting: (CallOut, Date)?
    private var step = -1

    func runStarted(_ run: ActiveRun) { reset(run); follow(run) }
    func stepStarted(_ run: ActiveRun, after outcome: TaskResult.Outcome) { reset(run); follow(run) }
    func runChanged(_ run: ActiveRun) { follow(run) }
    func runEnded(_ record: RunRecord, completed: Bool) { stopTimer(); said = []; waiting = nil; step = -1 }

    /// The run screen is (back) on: a run restored after the app was closed gets its call-outs again.
    func resume(_ run: ActiveRun) {
        if run.index != step { reset(run) }
        follow(run)
    }

    private func reset(_ run: ActiveRun) { said = []; waiting = nil; step = run.index }

    private func follow(_ run: ActiveRun) {
        if run.isPaused || run.isFinished || !Prefs.callOuts || Prefs.quiet { stopTimer(); waiting = nil; return }
        guard timer == nil else { return }
        let t = Timer(timeInterval: 1, repeats: true) { _ in Task { @MainActor in CallOuts.shared.tick() } }
        t.tolerance = 0.2
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func stopTimer() { timer?.invalidate(); timer = nil }

    private func tick() {
        guard Prefs.callOuts, !Prefs.quiet, let run = AppHandles.runs?.run, !run.isPaused, let task = run.current else {
            stopTimer(); waiting = nil; return
        }
        if run.index != step { reset(run) }
        let now = Date(), planned = task.plannedSeconds, elapsed = run.elapsed(now)
        said = CallOutRule.kept(planned: planned, elapsed: elapsed, said: said)
        if let c = CallOutRule.due(planned: planned, elapsed: elapsed, said: said) {
            said.insert(c)
            waiting = (c, now)
        }
        guard let (c, at) = waiting else { return }
        if now.timeIntervalSince(at) > 10 { waiting = nil; return }    // too late to be true
        guard !Shout.shared.isBusy, !SoundDesk.shared.interrupted else { return }
        waiting = nil
        Shout.shared.say(c.line)
    }
}
