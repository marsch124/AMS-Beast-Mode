import Foundation

/// A Beast Mode that is running right now, on this device.
/// Everything is worked out from moments in time, never from a ticking counter, so the clock is right
/// after the screen went dark or the app was closed.
public struct ActiveRun: Codable, Equatable, Sendable {
    public struct Step: Codable, Equatable, Sendable {
        public var name: String
        public var plannedSeconds: Int
        public var actualSeconds: Int?
        public var outcome: TaskResult.Outcome?
        public init(name: String, plannedSeconds: Int) { self.name = name; self.plannedSeconds = plannedSeconds }
    }

    public var id: UUID
    public var listID: UUID
    public var listName: String
    public var paint: Int
    public var startedAt: Date
    public var steps: [Step]
    /// The task that is on now; steps.count once all are through.
    public var index: Int
    /// When the task that is on began (moved later by every pause).
    public var stepStartedAt: Date
    public var pausedAt: Date?
    /// 0.7, taken from the list at the start. Optional so a run saved by an older version still reads.
    public var hard: Bool?
    public var sound: String?
    public var playlist: String?
    public var isHard: Bool { hard ?? false }

    public init(list: BeastList, now: Date) {
        id = UUID(); listID = list.id; listName = list.name; paint = list.paint; startedAt = now
        hard = list.hard; sound = list.sound; playlist = list.playlist
        steps = list.tasks.map { Step(name: $0.name, plannedSeconds: max($0.minutes, 1) * 60) }
        index = 0; stepStartedAt = now; pausedAt = nil
    }

    public var isFinished: Bool { index >= steps.count }
    public var isPaused: Bool { pausedAt != nil }
    public var current: Step? { isFinished ? nil : steps[index] }
    public var next: Step? { index + 1 < steps.count ? steps[index + 1] : nil }

    /// Seconds spent on the task that is on.
    public func elapsed(_ now: Date) -> Int {
        guard !isFinished else { return 0 }
        return max(0, Int((pausedAt ?? now).timeIntervalSince(stepStartedAt).rounded(.down)))
    }
    /// Seconds left of the task that is on; below zero = over its time.
    public func remaining(_ now: Date) -> Int { (current?.plannedSeconds ?? 0) - elapsed(now) }
    public func isOver(_ now: Date) -> Bool { !isFinished && remaining(now) < 0 }
    /// The moment the task's time is up (for the alarm). nil while paused or finished.
    public var stepEnd: Date? {
        guard let c = current, pausedAt == nil else { return nil }
        return stepStartedAt.addingTimeInterval(TimeInterval(c.plannedSeconds))
    }
    /// 0…1 of the task's time used.
    public func fraction(_ now: Date) -> Double {
        guard let c = current, c.plannedSeconds > 0 else { return 1 }
        return min(1, max(0, Double(elapsed(now)) / Double(c.plannedSeconds)))
    }

    /// When the whole Beast Mode was planned to end, counted from its real start.
    public var plannedEnd: Date { startedAt.addingTimeInterval(TimeInterval(steps.reduce(0) { $0 + $1.plannedSeconds })) }
    /// When it will end as things stand: the rest of this task, then every later task at its planned time.
    public func projectedEnd(_ now: Date) -> Date {
        guard !isFinished else { return now }
        let later = steps[(index + 1)...].reduce(0) { $0 + $1.plannedSeconds }
        return now.addingTimeInterval(TimeInterval(max(remaining(now), 0) + later))
    }
    /// Minutes late (+) or early (−) against the plan, rounded to whole minutes.
    public func lateMinutes(_ now: Date) -> Int {
        Int((projectedEnd(now).timeIntervalSince(plannedEnd) / 60).rounded())
    }

    /// Ticks the task that is on as done or skipped and moves to the next one.
    public mutating func finishStep(_ outcome: TaskResult.Outcome, now: Date) {
        guard !isFinished else { return }
        steps[index].actualSeconds = outcome == .skipped ? 0 : elapsed(now)
        steps[index].outcome = outcome
        index += 1
        stepStartedAt = now
        pausedAt = nil
    }

    public mutating func pause(_ now: Date) { if pausedAt == nil, !isFinished, !isHard { pausedAt = now } }
    public mutating func resume(_ now: Date) {
        guard let p = pausedAt else { return }
        stepStartedAt = stepStartedAt.addingTimeInterval(now.timeIntervalSince(p))
        pausedAt = nil
    }
    /// Gives the task that is on more time.
    public mutating func addMinutes(_ minutes: Int) {
        guard !isFinished else { return }
        steps[index].plannedSeconds += minutes * 60
    }

    /// What is kept once every task is through.
    public func record(endedAt: Date) -> RunRecord {
        RunRecord(id: id, listID: listID, listName: listName, paint: paint, startedAt: startedAt, endedAt: endedAt,
                  results: steps.map { TaskResult(name: $0.name, plannedSeconds: $0.plannedSeconds, actualSeconds: $0.actualSeconds ?? 0, outcome: $0.outcome ?? .skipped) },
                  changedAt: endedAt, hard: isHard)
    }

    /// "07:42" for a count of seconds (also over an hour: "1:02:05").
    public static func clock(_ seconds: Int) -> String {
        let s = abs(seconds)
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60) : String(format: "%02d:%02d", s / 60, s % 60)
    }
}
