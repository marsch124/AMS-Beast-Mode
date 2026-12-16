import XCTest
@testable import BeastCore

final class RulesTests: XCTestCase {
    let c = Schedule.calendar(TimeZone(identifier: "Europe/Stockholm")!)
    func at(_ day: String, _ minute: Int) -> Date { Schedule.date(day: day, minute: minute, c)! }

    func testWeekdaysEverySecondWeek() {
        // Invented: Mon + Fri at 07:00, every 2nd week, counted from the week of Mon 4 Jan 2027.
        let list = BeastList(name: "Morning attack", tasks: [BeastTask(name: "Make the bed", minutes: 3)], startMinute: 420,
                             weekdays: [1, 5], everyWeeks: 2, weekAnchor: "2027-01-06")
        XCTAssertEqual(Schedule.nextStart(list, after: at("2027-01-04", 400), c), at("2027-01-04", 420))
        XCTAssertEqual(Schedule.nextStart(list, after: at("2027-01-04", 420), c), at("2027-01-08", 420))
        // The week of 11 Jan is an off week: the next one is Mon 18 Jan.
        XCTAssertEqual(Schedule.nextStart(list, after: at("2027-01-08", 421), c), at("2027-01-18", 420))
        XCTAssertEqual(Schedule.repeatText(list), "Every 2nd week · Mon Fri")
    }

    func testOneDayListAndNoTime() {
        var list = BeastList(name: "Garage raid", startMinute: 600, day: "2027-02-06")
        XCTAssertEqual(Schedule.nextStart(list, after: at("2027-02-01", 0), c), at("2027-02-06", 600))
        XCTAssertNil(Schedule.nextStart(list, after: at("2027-02-06", 600), c))
        list.startMinute = nil
        XCTAssertNil(Schedule.nextStart(list, after: at("2027-02-01", 0), c))
    }

    func testRunClockOverTimePauseAndEnd() {
        let list = BeastList(name: "Inbox zero", tasks: [BeastTask(name: "Sort", minutes: 10), BeastTask(name: "Answer", minutes: 15)])
        let t0 = at("2027-01-04", 420)
        var run = ActiveRun(list: list, now: t0)
        XCTAssertEqual(run.remaining(t0.addingTimeInterval(138)), 462)
        XCTAssertEqual(run.lateMinutes(t0.addingTimeInterval(138)), 0)
        // Two minutes over the first task: the end moves two minutes.
        let over = t0.addingTimeInterval(720)
        XCTAssertTrue(run.isOver(over))
        XCTAssertEqual(run.remaining(over), -120)
        XCTAssertEqual(run.lateMinutes(over), 2)
        // A pause of five minutes does not count as time on the task.
        run.pause(over); run.resume(over.addingTimeInterval(300))
        XCTAssertEqual(run.elapsed(over.addingTimeInterval(300)), 720)
        run.finishStep(.done, now: over.addingTimeInterval(300))
        XCTAssertEqual(run.steps[0].actualSeconds, 720)
        run.finishStep(.skipped, now: over.addingTimeInterval(360))
        XCTAssertTrue(run.isFinished)
        let record = run.record(endedAt: over.addingTimeInterval(360))
        XCTAssertEqual(record.doneCount, 1); XCTAssertEqual(record.skippedCount, 1)
        XCTAssertEqual(ActiveRun.clock(462), "07:42")
    }
}
