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

    func testMonthlyOnADayAndOnTheNthWeekday() {
        // Invented: the 31st at 09:00 — February 2027 has 28 days, so it is the 28th there.
        var list = BeastList(name: "Garage raid", startMinute: 540, monthDay: 31)
        XCTAssertEqual(Schedule.nextStart(list, after: at("2027-01-31", 540), c), at("2027-02-28", 540))
        XCTAssertEqual(Schedule.nextStart(list, after: at("2027-02-28", 540), c), at("2027-03-31", 540))
        XCTAssertEqual(Schedule.repeatText(list), "Monthly · the 31st")
        // The first Monday of each month: 1 Feb 2027 and 1 Mar 2027 are Mondays, then 5 Apr.
        list = BeastList(name: "Garage raid", startMinute: 540, monthWeek: 1, monthWeekday: 1)
        XCTAssertEqual(Schedule.nextStart(list, after: at("2027-01-05", 0), c), at("2027-02-01", 540))
        XCTAssertEqual(Schedule.nextStart(list, after: at("2027-03-01", 540), c), at("2027-04-05", 540))
        XCTAssertEqual(Schedule.repeatText(list), "1st Mon of the month")
        // The last Friday: 26 Feb 2027.
        list.monthWeek = 5; list.monthWeekday = 5
        XCTAssertEqual(Schedule.nextStart(list, after: at("2027-02-01", 0), c), at("2027-02-26", 540))
        XCTAssertEqual(Schedule.repeatText(list), "Last Fri of the month")
    }

    func testDoubleNodIsFoundAndOtherMovesAreNot() {
        // Invented readings, 25 a second. A nod = the head dips 0.3 rad and is back in 0.4 s.
        func run(_ shape: (Double) -> Double, seconds: Double) -> Int {
            var d = NodDetector(); var hits = 0
            for i in 0..<Int(seconds * 25) { let t = Double(i) / 25; if d.feed(time: t, tilt: shape(t)) { hits += 1 } }
            return hits
        }
        func dip(_ t: Double, at: Double) -> Double { t >= at && t < at + 0.4 ? -0.3 * sin((t - at) / 0.4 * .pi) : 0 }
        XCTAssertEqual(run({ dip($0, at: 1) + dip($0, at: 1.6) }, seconds: 4), 1)          // two nods: Done once
        XCTAssertEqual(run({ dip($0, at: 1) }, seconds: 4), 0)                              // one nod: nothing
        XCTAssertEqual(run({ dip($0, at: 1) + dip($0, at: 3.5) }, seconds: 6), 0)          // two nods too far apart
        XCTAssertEqual(run({ $0 > 1 ? -0.4 : 0 }, seconds: 5), 0)                           // looking down and staying there
        XCTAssertEqual(run({ 0.03 * sin($0 * 9) }, seconds: 6), 0)                          // small wobble while walking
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

final class QuoteBagTests: XCTestCase {
    /// Seven starts give all seven shouts once; the next bag does not open with the one just heard.
    func testEveryShoutOnceThenNoRepeatAtTheSeam() {
        var bag = QuoteBag()
        let first = (0..<7).map { _ in bag.next() }
        XCTAssertEqual(Set(first), Set(QuoteBag.quotes))
        let second = bag.next(shuffle: { _ in Array(first.reversed()) })   // would open with the last one heard
        XCTAssertNotEqual(second, first.last)
    }

    /// The task's name comes first, then the shout; no name = only the shout.
    func testTheTaskNameIsSaidFirst() {
        XCTAssertEqual(QuoteBag.spoken(task: " Make the bed ", quote: "Stay hard!"), "Make the bed. Stay hard!")
        XCTAssertEqual(QuoteBag.spoken(task: "Go!", quote: "Stay hard!"), "Go! Stay hard!")
        XCTAssertEqual(QuoteBag.spoken(task: "", quote: "Stay hard!"), "Stay hard!")
        // 0.7: the owner's own shouts.
        XCTAssertEqual(QuoteBag.spoken(task: "Make the bed", quote: ""), "Make the bed")
        XCTAssertEqual(QuoteBag.clean(["  Go \n now ", "", "Go now", "Push!"]), ["Go now", "Push!"])
        XCTAssertEqual(QuoteBag.clean(Array(repeating: "x", count: 3) + (0..<40).map { "Shout \($0)" }).count, QuoteBag.maxShouts)
        var own = QuoteBag(quotes: ["One", "Two"])
        XCTAssertEqual(Set([own.next(), own.next()]), ["One", "Two"])
        own.use([]); XCTAssertEqual(own.next(), "")
        own.use(["Only"]); XCTAssertEqual(own.next(), "Only"); XCTAssertEqual(own.next(), "Only")
    }
}

final class ParagonLineTests: XCTestCase {
    /// The list and the task are added by themselves, and the line reads back the way PARAGON reads it.
    func testTheNoteCarriesListAndTaskAndReadsBackAsOneInboxLine() throws {
        let raw = try ParagonLine.data(note: " Buy new sponges ", list: "Noon attack", task: "Take out the dishes", now: Date(timeIntervalSince1970: 0))
        XCTAssertEqual(raw.last, 0x0A)
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601
        let line = try d.decode(ParagonLine.Waiting.self, from: raw.dropLast())
        XCTAssertEqual(line.text, "Buy new sponges — Beast Mode: Noon attack · Take out the dishes")
        XCTAssertEqual(line.target, .inbox)
        XCTAssertTrue(line.asTask)
        XCTAssertEqual(String(decoding: raw, as: UTF8.self).contains("\"inbox\":{}"), true)
    }
}

final class TonesTests: XCTestCase {
    func testTheHappyTonesRiseAndMakeAWholeSound() {
        let notes = Tones.happy
        XCTAssertEqual(notes.map(\.hz), notes.map(\.hz).sorted(), "each note higher than the last")
        let wav = Tones.wav(notes, sampleRate: 8000)
        XCTAssertEqual(String(decoding: wav.prefix(4), as: UTF8.self), "RIFF")
        let samples = notes.reduce(0) { $0 + Int($1.seconds * 8000) }
        XCTAssertEqual(wav.count, 44 + samples * 2)
        XCTAssertLessThan(Tones.seconds(Tones.beep), 0.3, "the beep stays short")
    }
}
