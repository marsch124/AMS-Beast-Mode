import Foundation

/// Invented lists and Beast Modes — for tests, guide pictures and the "-sample" start. Nothing here is real.
public enum Sample {
    private static func id(_ n: Int) -> UUID { UUID(uuidString: String(format: "5A3B1E00-0000-4000-8000-%012d", n))! }
    private static func tasks(_ base: Int, _ items: [(String, Int)]) -> [BeastTask] {
        items.enumerated().map { BeastTask(id: id(base + $0.offset), name: $0.element.0, minutes: $0.element.1) }
    }

    public static var data: AppData { data(now: Date()) }

    public static func data(now: Date, calendar: Calendar = Schedule.calendar()) -> AppData {
        let made = Date(timeIntervalSince1970: 1_796_000_000)      // one fixed, whole-second moment
        let morning = BeastList(id: id(1), name: "Morning attack", paint: 0, tasks: tasks(100, [
            ("Make the bed", 3), ("Cold shower", 5), ("Plan the day", 10), ("Answer mail", 15), ("Tidy the desk", 7), ("Water the plants", 5),
        ]), startMinute: 7 * 60, weekdays: [1, 3, 5], inCalendar: true, reminders: true, order: 0, changedAt: made)
        let desk = BeastList(id: id(2), name: "Desk clear-out", paint: 1, tasks: tasks(200, [
            ("Clear the surface", 5), ("Sort the papers", 10), ("Wipe the desk", 5), ("Empty the bin", 3), ("Cables in order", 7),
        ]), startMinute: 10 * 60, weekdays: [6], reminders: false, order: 1, changedAt: made)
        let inbox = BeastList(id: id(3), name: "Inbox zero", paint: 2, tasks: tasks(300, [
            ("Delete the junk", 5), ("Answer the quick ones", 10), ("File the rest", 5), ("Plan the long ones", 5),
        ]), startMinute: 16 * 60, weekdays: [1, 2, 3, 4, 5, 6, 7], reminders: false, order: 2, changedAt: made)
        let garage = BeastList(id: id(4), name: "Garage raid", paint: 3, tasks: tasks(400, [
            ("Empty the shelves", 15), ("Sort keep or go", 20), ("Sweep the floor", 10), ("Hang the tools", 15),
            ("Bikes in a row", 10), ("Boxes labelled", 10), ("Load the car for the tip", 10),
        ]), startMinute: 9 * 60, monthWeek: 1, monthWeekday: 6, reminders: false, order: 3, changedAt: made)

        // Two finished Beast Modes of "Morning attack": yesterday and three days ago, both from 07:00.
        func run(_ n: Int, daysAgo: Int, actual: [Int], skipped: Int?) -> RunRecord {
            let day = calendar.date(byAdding: .day, value: -daysAgo, to: calendar.startOfDay(for: now)) ?? now
            let start = (calendar.date(bySettingHour: 7, minute: 0, second: 0, of: day) ?? day).toMillisecond
            let results = morning.tasks.enumerated().map { i, t in
                TaskResult(name: t.name, plannedSeconds: t.minutes * 60, actualSeconds: actual[i], outcome: i == skipped ? .skipped : .done)
            }
            let end = start.addingTimeInterval(TimeInterval(actual.reduce(0, +)))
            return RunRecord(id: id(n), listID: morning.id, listName: morning.name, paint: morning.paint, startedAt: start, endedAt: end,
                             results: results, changedAt: end)
        }
        let runs = [
            run(11, daysAgo: 1, actual: [150, 310, 545, 1010, 380, 260], skipped: nil),        // 44 min 15 s of 45 min
            run(12, daysAgo: 3, actual: [170, 12, 640, 830, 455, 290], skipped: 1),            // the cold shower skipped
        ]
        return AppData(lists: [morning, desk, inbox, garage], runs: runs)
    }
}
