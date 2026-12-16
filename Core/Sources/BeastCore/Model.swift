import Foundation

// What AMS Beast Mode keeps: lists of tasks, and the Beast Modes that were run.
// The reading and writing of these (tolerant, per record) lives in ModelCoding.swift.
// 🚨 Nothing real ever lives in this repository: every example, test and picture uses invented lists.

public enum Limits {
    /// At most seven lists, and seven tasks in a list.
    public static let maxLists = 7
    public static let maxTasks = 7
    public static let maxMinutes = 120
    public static let maxEveryWeeks = 4
}

/// One thing to do, and how long it may take.
public struct BeastTask: Identifiable, Equatable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var minutes: Int
    public init(id: UUID = UUID(), name: String = "", minutes: Int = 3) {
        self.id = id; self.name = name; self.minutes = minutes
    }
}

/// A list of up to seven tasks, done in one go: one Beast Mode.
public struct BeastList: Identifiable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    /// Which of the seven colours (0…6).
    public var paint: Int
    public var tasks: [BeastTask]
    /// Start time as minutes after midnight (420 = 07:00). nil = no time set.
    public var startMinute: Int?
    /// The one day of a list that does not repeat, "yyyy-MM-dd". nil = no day set.
    public var day: String?
    /// The days it repeats on: 1 = Monday … 7 = Sunday. Empty = does not repeat.
    public var weekdays: [Int]
    /// Every week (1), every 2nd, 3rd or 4th week.
    public var everyWeeks: Int
    /// A day in the week the counting of "every N weeks" starts from, "yyyy-MM-dd".
    public var weekAnchor: String?
    /// Every month on this day: 1…31; 32 = the last day. A month without that day takes its last day. nil = not so.
    public var monthDay: Int?
    /// Every month on the 1st…4th (5 = last) `monthWeekday` (1 = Monday … 7 = Sunday). nil = not so.
    public var monthWeek: Int?
    public var monthWeekday: Int?
    /// The owner's switch: show this list as an event in Apple Calendar.
    public var inCalendar: Bool
    /// The calendar's own name for that event, so any device finds it again.
    public var calendarEventID: String?
    /// The app's own reminders for this list (at start time and 10 minutes before).
    public var reminders: Bool
    /// Place among the lists.
    public var order: Int
    public var changedAt: Date
    /// Set when the list was removed; the record stays so other devices learn of it.
    public var removedAt: Date?
    /// 0.7: the background sound while this list runs — a `BackSound` name; "" = none.
    public var sound: String
    /// 0.7: hard mode — no Pause and no Skip while this list runs.
    public var hard: Bool
    /// The music that starts with this list: a Spotify playlist, "spotify:playlist:<22 letters and digits>"; "" = none.
    /// (0.7 kept an Apple Music playlist's NAME here; such a name is read as none since 0.8.)
    public var playlist: String
    /// 0.8: that playlist's name as Spotify gave it, for showing; "" = not known.
    public var playlistName: String
    /// 0.8: set when the list was archived — off the front page, no reminders, no calendar event, no Siri start,
    /// not counted among the seven. nil = an everyday list.
    public var archivedAt: Date?

    public init(id: UUID = UUID(), name: String = "", paint: Int = 0, tasks: [BeastTask] = [], startMinute: Int? = nil,
                day: String? = nil, weekdays: [Int] = [], everyWeeks: Int = 1, weekAnchor: String? = nil,
                monthDay: Int? = nil, monthWeek: Int? = nil, monthWeekday: Int? = nil,
                inCalendar: Bool = false, calendarEventID: String? = nil, reminders: Bool = true, order: Int = 0,
                changedAt: Date = Date(), removedAt: Date? = nil, sound: String = "", hard: Bool = false, playlist: String = "",
                playlistName: String = "", archivedAt: Date? = nil) {
        self.id = id; self.name = name; self.paint = paint; self.tasks = tasks; self.startMinute = startMinute
        self.day = day; self.weekdays = weekdays; self.everyWeeks = everyWeeks; self.weekAnchor = weekAnchor
        self.monthDay = monthDay; self.monthWeek = monthWeek; self.monthWeekday = monthWeekday
        self.inCalendar = inCalendar; self.calendarEventID = calendarEventID; self.reminders = reminders
        self.order = order; self.changedAt = changedAt; self.removedAt = removedAt
        self.sound = sound; self.hard = hard; self.playlist = playlist
        self.playlistName = playlistName; self.archivedAt = archivedAt
    }

    public var totalMinutes: Int { tasks.reduce(0) { $0 + $1.minutes } }
    /// Every month, on a day of the month or on the nth weekday.
    public var isMonthly: Bool { weekdays.isEmpty && (monthDay != nil || (monthWeek != nil && monthWeekday != nil)) }
    public var repeats: Bool { !weekdays.isEmpty || isMonthly }
    public var isRemoved: Bool { removedAt != nil }
    public var isArchived: Bool { archivedAt != nil }
}

/// How one task of a finished Beast Mode went.
public struct TaskResult: Equatable, Sendable, Codable {
    public enum Outcome: String, Codable, Sendable { case done, skipped }
    public var name: String
    public var plannedSeconds: Int
    public var actualSeconds: Int
    public var outcome: Outcome
    public init(name: String, plannedSeconds: Int, actualSeconds: Int, outcome: Outcome) {
        self.name = name; self.plannedSeconds = plannedSeconds; self.actualSeconds = actualSeconds; self.outcome = outcome
    }
}

/// One Beast Mode that was run to its end.
public struct RunRecord: Identifiable, Equatable, Sendable {
    public var id: UUID
    public var listID: UUID
    public var listName: String
    public var paint: Int
    public var startedAt: Date
    public var endedAt: Date
    public var results: [TaskResult]
    public var changedAt: Date
    public var removedAt: Date?
    /// 0.7: the file name of the proof photo taken at the end (in the app's "Photos" folder); nil = none.
    public var photo: String?
    /// 0.7: it was run in hard mode (no Pause, no Skip).
    public var hard: Bool
    public init(id: UUID = UUID(), listID: UUID, listName: String, paint: Int, startedAt: Date, endedAt: Date,
                results: [TaskResult], changedAt: Date = Date(), removedAt: Date? = nil, photo: String? = nil, hard: Bool = false) {
        self.id = id; self.listID = listID; self.listName = listName; self.paint = paint; self.startedAt = startedAt
        self.endedAt = endedAt; self.results = results; self.changedAt = changedAt; self.removedAt = removedAt
        self.photo = photo; self.hard = hard
    }
    public var plannedSeconds: Int { results.reduce(0) { $0 + $1.plannedSeconds } }
    public var actualSeconds: Int { results.reduce(0) { $0 + $1.actualSeconds } }
    public var doneCount: Int { results.filter { $0.outcome == .done }.count }
    public var skippedCount: Int { results.filter { $0.outcome == .skipped }.count }
    public var isRemoved: Bool { removedAt != nil }
}
