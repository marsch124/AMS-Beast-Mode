import EventKit
import BeastCore

/// Keeps ONE event in Apple Calendar in step with a list that has "Show in Calendar" on.
/// The event is found again through its external identifier, which is the same on every device.
@MainActor
enum CalendarSync {
    private static let store = EKEventStore()
    private static var underTest: Bool { ProcessInfo.processInfo.arguments.contains("-uiTesting") }
    static let accessOff = "Calendar access is off. Allow it in Settings › Privacy › Calendars."

    /// Calendar access is given already (asking nothing).
    static var hasAccess: Bool { !underTest && EKEventStore.authorizationStatus(for: .event) == .fullAccess }

    /// Creates or updates the list's event, or removes it when the list is not (or can no longer be) in the calendar.
    /// Returns the identifier to keep in `calendarEventID`, and a sentence for the owner when it did not work.
    static func apply(_ list: BeastList) async -> (eventID: String?, problem: String?) {
        if underTest { return (list.inCalendar ? "test-event" : nil, nil) }
        let c = Schedule.calendar()
        guard list.inCalendar, !list.isRemoved, !list.isArchived, let start = eventStart(list, c) else {
            // Not in the calendar: take the event away if there is one. On trouble the identifier is kept for a later try.
            if let problem = await remove(list) { return (list.calendarEventID, problem) }
            return (nil, nil)
        }
        guard await allowed() else { return (list.calendarEventID, accessOff) }

        let event: EKEvent
        if let found = existing(list) { event = found }
        else {
            guard let cal = store.defaultCalendarForNewEvents else {
                return (list.calendarEventID, "No calendar to put the event in. Pick a default calendar in Settings › Calendar.")
            }
            event = EKEvent(eventStore: store)
            event.calendar = cal
        }
        let name = list.name.trimmingCharacters(in: .whitespacesAndNewlines)
        event.title = "Beast Mode: " + (name.isEmpty ? "List" : name)
        event.isAllDay = false
        event.timeZone = c.timeZone
        event.startDate = start
        event.endDate = start.addingTimeInterval(TimeInterval(max(list.totalMinutes, 1) * 60))
        event.notes = list.tasks.enumerated().map { "\($0.offset + 1). \($0.element.name) — \($0.element.minutes) min" }.joined(separator: "\n")
        // No alarm: the app has its own reminders.
        event.alarms = nil
        event.recurrenceRules = list.repeats ? [rule(list)] : nil
        do {
            try store.save(event, span: .futureEvents, commit: true)
        } catch {
            return (list.calendarEventID, "The calendar event was not saved: \(error.localizedDescription)")
        }
        guard let id = event.calendarItemExternalIdentifier, !id.isEmpty else {
            return (list.calendarEventID, "The event is in the calendar, but the calendar gave it no name to find it by.")
        }
        return (id, nil)
    }

    /// Removes the list's event. Returns a sentence for the owner when it did not work, otherwise nil.
    static func remove(_ list: BeastList) async -> String? {
        if underTest { return nil }
        guard list.calendarEventID != nil else { return nil }
        guard await allowed() else { return accessOff }
        // Not found = already gone (the owner removed it in Calendar).
        guard let event = existing(list) else { return nil }
        do {
            try store.remove(event, span: .futureEvents, commit: true)
            return nil
        } catch {
            return "The calendar event was not removed: \(error.localizedDescription)"
        }
    }

    // MARK: The parts

    /// Asks once; afterwards the owner's answer stands.
    private static func allowed() async -> Bool {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: return true
        case .notDetermined: return (try? await store.requestFullAccessToEvents()) ?? false
        default: return false
        }
    }

    /// A repeating list: its next start. A one-day list: its day and time, also when that has passed.
    private static func eventStart(_ list: BeastList, _ c: Calendar) -> Date? {
        guard let minute = list.startMinute else { return nil }
        if list.repeats { return Schedule.nextStart(list, after: Date(), c) }
        guard let day = list.day else { return nil }
        return Schedule.date(day: day, minute: minute, c)
    }

    /// The event this list already has (for a repeating one: the first of the row).
    private static func existing(_ list: BeastList) -> EKEvent? {
        guard let id = list.calendarEventID, !id.isEmpty else { return nil }
        let events = store.calendarItems(withExternalIdentifier: id).compactMap { $0 as? EKEvent }
        return events.min { $0.startDate < $1.startDate }
    }

    /// Weekly, every N weeks, on the chosen days. The list counts 1 = Monday … 7 = Sunday;
    /// the calendar counts 1 = Sunday … 7 = Saturday.
    private static func rule(_ list: BeastList) -> EKRecurrenceRule {
        let days = Set(list.weekdays.filter { (1...7).contains($0) }).sorted()
            .compactMap { EKWeekday(rawValue: $0 % 7 + 1) }.map { EKRecurrenceDayOfWeek($0) }
        if list.isMonthly {
            if let d = list.monthDay {
                // The 29th to 31st fall on the month's last day when it is shorter: "the last of 28…d".
                let dayList: [NSNumber] = d >= 32 ? [-1] : (d <= 28 ? [NSNumber(value: d)] : (28...d).map { NSNumber(value: $0) })
                return EKRecurrenceRule(recurrenceWith: .monthly, interval: 1, daysOfTheWeek: nil, daysOfTheMonth: dayList,
                                        monthsOfTheYear: nil, weeksOfTheYear: nil, daysOfTheYear: nil, setPositions: (29...31).contains(d) ? [-1] : nil, end: nil)
            }
            let w = list.monthWeek ?? 1, wd = min(max(list.monthWeekday ?? 1, 1), 7)
            let day = EKRecurrenceDayOfWeek(EKWeekday(rawValue: wd % 7 + 1) ?? .monday, weekNumber: w >= 5 ? -1 : w)
            return EKRecurrenceRule(recurrenceWith: .monthly, interval: 1, daysOfTheWeek: [day], daysOfTheMonth: nil,
                                    monthsOfTheYear: nil, weeksOfTheYear: nil, daysOfTheYear: nil, setPositions: nil, end: nil)
        }
        let every = min(max(list.everyWeeks, 1), Limits.maxEveryWeeks)
        return EKRecurrenceRule(recurrenceWith: .weekly, interval: every, daysOfTheWeek: days, daysOfTheMonth: nil,
                                monthsOfTheYear: nil, weeksOfTheYear: nil, daysOfTheYear: nil, setPositions: nil, end: nil)
    }
}
