import SwiftUI
import BeastCore

/// The Beast Mode that is running on this device, and the one that just ended.
/// Kept in this device's settings after every change, so it is still there when the app was closed.
@MainActor
final class RunCenter: ObservableObject {
    @Published private(set) var run: ActiveRun?
    /// The run that just ended; its summary is on screen until the owner closes it.
    @Published var finished: RunRecord? {
        // The summary was closed: "Moved to Archived" was seen there, so it need not be shown again at the next start.
        didSet { if finished == nil { store.defaults.removeObject(forKey: Self.movedKey) } }
    }
    /// 0.9: the app was closed while the summary with "Moved to Archived" was on: the front page shows it once,
    /// with Undo, at the next start. (Kept on this device.)
    @Published var archiveNote: UUID?
    private static let movedKey = "movedToArchiveList"
    /// Is the running clock on screen (or is the owner looking at the lists)?
    @Published var showing = false
    /// 0.9: the list of the run that just ended was moved to Archived by itself (a one-off list, run to its end).
    /// The summary shows "Moved to Archived" with Undo while this is set.
    @Published private(set) var movedToArchive: UUID?

    /// A page (a list, Settings, the log …) lies over the front page and the clock. Set by the front page.
    var pageOpen = false { didSet { if !waiting.isEmpty { goOnSoon() } } }
    /// The All keys window lies over everything too.
    var keysOpen = false { didSet { if !waiting.isEmpty { goOnSoon() } } }
    /// The open pages where something may be typed (`holdsReminders`): only these make a tapped reminder wait.
    private var typingPages: Set<UUID> = []
    private var covered: Bool { pageOpen || keysOpen || !typingPages.isEmpty }
    private struct Waiting { let act: () -> Void; let isStart: Bool; let since = Date() }
    private var waiting: [Waiting] = [] { didSet { if reminderWaits == waiting.isEmpty { reminderWaits = !waiting.isEmpty } } }
    /// A tapped reminder waits for the page where he types: that page says so.
    @Published private(set) var reminderWaits = false
    private var goingOn = false
    /// A start that waited longer than this is dropped: the clock must not start long after the tap.
    private static let startPatience: TimeInterval = 10 * 60

    /// What a tapped reminder asks for: at once, after closing pages where nothing is typed (Settings, the log, the guide …).
    /// A page where he types is never closed: then it waits until he closes it. In the order tapped.
    func whenPageCloses(isStart: Bool = false, _ act: @escaping () -> Void) {
        guard covered || !waiting.isEmpty else { act(); return }
        waiting.append(Waiting(act: act, isStart: isStart))
        if covered, typingPages.isEmpty { closePages() } else { goOnSoon() }
    }
    func typing(_ page: UUID, _ open: Bool) {
        if open { typingPages.insert(page) } else { typingPages.remove(page) }
        if !waiting.isEmpty { goOnSoon() }
    }
    private func closePages() { NotificationCenter.default.post(name: .beastClosePages, object: nil) }
    private func goOnSoon() {
        // The page closes first (two sheets cannot swap in one step); one at a time, as the first may open a page itself.
        guard !goingOn else { return }
        goingOn = true
        // Longer than the 0.35 s between the new-list chooser and the list page it opens, so a start never slips in between.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in
            guard let self else { return }
            self.goingOn = false
            guard !self.waiting.isEmpty else { return }
            if self.covered { if self.typingPages.isEmpty { self.closePages() }; return }
            let next = self.waiting.removeFirst()
            if next.isStart, Date().timeIntervalSince(next.since) > Self.startPatience {
                self.store.say("The start you tapped waited more than 10 minutes, so it was dropped.")
            } else { next.act() }
            if !self.waiting.isEmpty { self.goOnSoon() }
        }
    }

    private let store: Store
    private static let key = "activeRun"

    init(store: Store) {
        self.store = store
        if let raw = store.defaults.data(forKey: Self.key), let saved = try? JSONDecoder().decode(ActiveRun.self, from: raw), !saved.isFinished {
            run = saved
            showing = true
        }
        if let raw = store.defaults.string(forKey: Self.movedKey) {
            archiveNote = UUID(uuidString: raw)
            store.defaults.removeObject(forKey: Self.movedKey)   // once
        }
        if store.isTestRun, ProcessInfo.processInfo.arguments.contains("-running"), let list = store.lists.first {
            // Pictures and tests: the first list, 2 min 18 s into its third task.
            var r = ActiveRun(list: list, now: Date().addingTimeInterval(-600))
            r.finishStep(.done, now: Date().addingTimeInterval(-420)); r.finishStep(.done, now: Date().addingTimeInterval(-138))
            run = r; showing = true
        }
        // Pictures and tests: the summary of the newest finished Beast Mode.
        if store.isTestRun, ProcessInfo.processInfo.arguments.contains("-summary") { finished = store.runs.first }
        // Pictures only: "-movedToArchive" shows the summary's "Moved to Archived" line.
        if store.isTestRun, ProcessInfo.processInfo.arguments.contains("-movedToArchive") { movedToArchive = finished?.listID }
    }

    func start(_ list: BeastList) {
        guard !list.tasks.isEmpty else { store.say("Add a task first."); return }
        if let r = run, !r.isFinished { store.say("\(r.listName) is still running."); showing = true; return }
        movedToArchive = nil; archiveNote = nil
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
        // 0.9: a list set for one day with a time (no repeat) is done for good once it was run to its end: it moves to Archived
        // (as Archive does: no reminders, no calendar event). Not after End. The summary offers Undo.
        movedToArchive = nil
        if let list = store.lists.first(where: { $0.id == r.listID }),
           ArchiveRule.afterRun(list, completed: completed, startedOn: Schedule.dayString(r.startedAt, Schedule.calendar())),
           store.archive(list, announce: false) { movedToArchive = list.id }
        finished = record
        if let id = movedToArchive { store.defaults.set(id.uuidString, forKey: Self.movedKey) }
        run = nil
        showing = false
        changed()
        RunListeners.all.forEach { $0.runEnded(record, completed: completed) }
    }

    /// Undo on the summary: the list comes back to the front page (refused, with a line, at seven lists).
    func undoMoveToArchive() {
        guard let id = movedToArchive else { return }
        guard let list = store.archived.first(where: { $0.id == id }) else { movedToArchive = nil; return }
        if store.bringBack(list) { movedToArchive = nil; store.defaults.removeObject(forKey: Self.movedKey) }
    }

    /// Undo on the front page's note (after the app was closed on the summary).
    func undoArchiveNote() {
        guard let id = archiveNote else { return }
        guard let list = store.archived.first(where: { $0.id == id }) else { archiveNote = nil; return }
        if store.bringBack(list) { archiveNote = nil }
    }

    /// After every change: keep it, re-plan the "time is up" alarm, refresh the Lock Screen clock.
    private func changed() {
        if let r = run, let raw = try? JSONEncoder().encode(r) { store.defaults.set(raw, forKey: Self.key) } else { store.defaults.removeObject(forKey: Self.key) }
        replan()
        if let r = run { LockScreenClock.show(r) } else { LockScreenClock.end() }
    }

    /// Reminders for the lists, plus the alarm of the task that is on.
    func replan() {
        Reminders.shared.plan(lists: store.lists, listsKnown: !store.lists.isEmpty || store.fileState == .ready, run: run) { [weak store] problem in
            if let problem { store?.say("The reminders could not be planned: \(problem)") }
        }
    }
}
