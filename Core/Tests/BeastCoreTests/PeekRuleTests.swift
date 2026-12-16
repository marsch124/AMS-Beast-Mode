import XCTest
@testable import BeastCore

final class PeekRuleTests: XCTestCase {
    func testTheBeastPopsUpNowAndThenNeverNagging() {
        // After a Done: the 1st, 4th, 7th — never the 2nd, 3rd, 5th, and never after Skip.
        let peeks = (1...8).filter { PeekRule.peeksAfterStep(doneSoFar: $0, outcome: .done) }
        XCTAssertEqual(peeks, [1, 4, 7])
        XCTAssertFalse(PeekRule.peeksAfterStep(doneSoFar: 1, outcome: .skipped))
        XCTAssertFalse(PeekRule.peeksAfterStep(doneSoFar: 0, outcome: .done))

        // Never two within 20 s; never with the switch off; never in a test run.
        let t = Date(timeIntervalSince1970: 1_796_000_000)
        XCTAssertTrue(PeekRule.mayShow(now: t, last: nil, switchOn: true, testRun: false))
        XCTAssertFalse(PeekRule.mayShow(now: t, last: t.addingTimeInterval(-19), switchOn: true, testRun: false))
        XCTAssertTrue(PeekRule.mayShow(now: t, last: t.addingTimeInterval(-20), switchOn: true, testRun: false))
        XCTAssertFalse(PeekRule.mayShow(now: t, last: nil, switchOn: false, testRun: false))
        XCTAssertFalse(PeekRule.mayShow(now: t, last: nil, switchOn: true, testRun: true))

        // The roar only when the list ran to its end; the wink once a day and never during a run.
        XCTAssertEqual(PeekRule.moodAtEnd(completed: true), .roar)
        XCTAssertNil(PeekRule.moodAtEnd(completed: false))
        XCTAssertTrue(PeekRule.winks(today: "2027-01-04", lastWinkDay: "2027-01-03", runIsOn: false))
        XCTAssertFalse(PeekRule.winks(today: "2027-01-04", lastWinkDay: "2027-01-04", runIsOn: false))
        XCTAssertFalse(PeekRule.winks(today: "2027-01-04", lastWinkDay: nil, runIsOn: true))

        // A pause: the yawn after 2 minutes. Words and how long each stays.
        XCTAssertEqual(PeekRule.yawnDue(pausedAt: t), t.addingTimeInterval(120))
        XCTAssertEqual(PeekMood.allCases.map(\.word), ["NICE.", "STILL THERE?", "BEAST!", "LET'S GO."])
        XCTAssertEqual(PeekMood.roar.holdSeconds, 2.6)
        XCTAssertEqual(PeekMood.nod.holdSeconds, 1.8)
    }
}
