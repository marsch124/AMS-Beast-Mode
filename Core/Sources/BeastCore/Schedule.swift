import Foundation

/// When a list is on: its one day, its weekdays every N weeks, or every month (a day, or the nth weekday).
public enum Schedule {
    /// Weeks start on Monday, in the given time zone.
    public static func calendar(_ zone: TimeZone = .current) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.minimumDaysInFirstWeek = 4
        c.timeZone = zone
        c.locale = Locale(identifier: "en_GB")
        return c
    }

    public static func dayString(_ date: Date, _ c: Calendar) -> String {
        let p = c.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", p.year ?? 0, p.month ?? 0, p.day ?? 0)
    }

    /// The start of the day written as "yyyy-MM-dd".
    public static func date(day: String, _ c: Calendar) -> Date? {
        let p = day.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return c.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
    }

    public static func date(day: String, minute: Int, _ c: Calendar) -> Date? {
        guard let d = date(day: day, c) else { return nil }
        return c.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: d)
    }

    /// 1 = Monday … 7 = Sunday.
    public static func weekday(_ date: Date, _ c: Calendar) -> Int {
        (c.component(.weekday, from: date) + 5) % 7 + 1
    }

    /// The Monday 00:00 of the week a date is in.
    public static func weekStart(_ date: Date, _ c: Calendar) -> Date {
        let start = c.startOfDay(for: date)
        return c.date(byAdding: .day, value: -(weekday(start, c) - 1), to: start) ?? start
    }

    /// Is the list on, on this day?
    public static func isOn(_ list: BeastList, day: Date, _ c: Calendar) -> Bool {
        guard list.repeats else { return list.day == dayString(day, c) }
        if list.isMonthly {
            let dom = c.component(.day, from: day)
            let last = c.range(of: .day, in: .month, for: day)?.count ?? 31
            if let d = list.monthDay { return dom == min(max(d, 1), last) }
            guard let w = list.monthWeek, let wd = list.monthWeekday, weekday(day, c) == wd else { return false }
            return w >= 5 ? dom + 7 > last : (dom - 1) / 7 + 1 == w
        }
        guard list.weekdays.contains(weekday(day, c)) else { return false }
        let every = min(max(list.everyWeeks, 1), Limits.maxEveryWeeks)
        guard every > 1 else { return true }
        guard let a = list.weekAnchor, let anchor = date(day: a, c) else { return true }
        let days = c.dateComponents([.day], from: weekStart(anchor, c), to: weekStart(day, c)).day ?? 0
        let weeks = Int((Double(days) / 7).rounded())
        return weeks >= 0 && weeks % every == 0
    }

    /// The next start after a moment; nil without a start time, or for a one-day list whose day has passed.
    public static func nextStart(_ list: BeastList, after: Date, _ c: Calendar) -> Date? {
        guard let minute = list.startMinute, !list.isRemoved, !list.isArchived else { return nil }   // 0.8: an archived list never starts
        if !list.repeats {
            guard let d = list.day, let at = date(day: d, minute: minute, c), at > after else { return nil }
            return at
        }
        let today = c.startOfDay(for: after)
        for step in 0...70 {   // the longest wait: a 5-week month before the next nth weekday
            guard let day = c.date(byAdding: .day, value: step, to: today), isOn(list, day: day, c),
                  let at = c.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day), at > after else { continue }
            return at
        }
        return nil
    }

    /// The coming starts, for reminders (at most `count`).
    public static func comingStarts(_ list: BeastList, after: Date, count: Int, _ c: Calendar) -> [Date] {
        var out: [Date] = []
        var from = after
        while out.count < count, let next = nextStart(list, after: from, c) {
            out.append(next)
            from = next
        }
        return out
    }

    public static let dayLetters = ["M", "T", "W", "T", "F", "S", "S"]
    public static let dayNames = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

    /// "07:00"
    public static func clock(_ minute: Int) -> String { String(format: "%02d:%02d", minute / 60, minute % 60) }

    /// "Mon Wed Fri", "Every day", "Every 2nd week · Mon", "Does not repeat".
    public static func repeatText(_ list: BeastList) -> String {
        guard list.repeats else { return "Does not repeat" }
        if list.isMonthly {
            if let d = list.monthDay { return d >= 32 ? "Monthly · last day" : "Monthly · the \(ordinal(d))" }
            let w = list.monthWeek ?? 1, wd = min(max(list.monthWeekday ?? 1, 1), 7)
            return (w >= 5 ? "Last" : ordinal(w)) + " \(dayNames[wd - 1]) of the month"
        }
        let days = list.weekdays.sorted()
        let names = days.count == 7 ? "Every day" : days.map { dayNames[min(max($0, 1), 7) - 1] }.joined(separator: " ")
        switch min(max(list.everyWeeks, 1), Limits.maxEveryWeeks) {
        case 2: return "Every 2nd week · " + names
        case 3: return "Every 3rd week · " + names
        case 4: return "Every 4th week · " + names
        default: return names
        }
    }

    /// "1st", "2nd", "3rd", "16th", "21st".
    public static func ordinal(_ n: Int) -> String {
        if (11...13).contains(n % 100) { return "\(n)th" }
        switch n % 10 { case 1: return "\(n)st"; case 2: return "\(n)nd"; case 3: return "\(n)rd"; default: return "\(n)th" }
    }
    public static let weekNames = ["First", "Second", "Third", "Fourth", "Last"]
    public static let fullDayNames = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

    /// The line under a list's name: "6 tasks · 45 min · Mon Wed Fri 07:00".
    public static func summary(_ list: BeastList, _ c: Calendar) -> String {
        let n = list.tasks.count
        var parts = ["\(n) task" + (n == 1 ? "" : "s"), "\(list.totalMinutes) min"]
        if let m = list.startMinute {
            if list.repeats { parts.append(repeatText(list) + " " + clock(m)) }
            else if let d = list.day, let at = date(day: d, c) {
                let f = DateFormatter(); f.calendar = c; f.timeZone = c.timeZone; f.locale = Locale(identifier: "en_GB"); f.dateFormat = "d MMM"
                parts.append(f.string(from: at) + " " + clock(m))
            } else { parts.append(clock(m) + ", no day set") }
        } else { parts.append("no time set") }
        return parts.joined(separator: " · ")
    }
}
