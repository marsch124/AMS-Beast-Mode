import XCTest
@testable import BeastCore

final class LearnedTests: XCTestCase {
    // Invented: a list "Morning attack" whose task "Cold shower" is planned at 5 min.
    let list = UUID()
    func run(_ daysAgo: Int, _ seconds: Int, _ outcome: TaskResult.Outcome = .done, name: String = "Cold shower", list: UUID? = nil) -> RunRecord {
        let start = Date(timeIntervalSince1970: 1_800_000_000 - Double(daysAgo) * 86_400)
        return RunRecord(listID: list ?? self.list, listName: "Morning attack", paint: 0, startedAt: start, endedAt: start.addingTimeInterval(600),
                         results: [TaskResult(name: name, plannedSeconds: 300, actualSeconds: seconds, outcome: outcome)])
    }

    func testLearnsTheMiddleOfTheNewestFive() {
        // Fewer than 3 Done ones: nothing. Skipped, under 20 s and another list's runs do not count.
        var runs = [run(1, 400), run(2, 410), run(3, 0, .skipped), run(4, 12), run(5, 900, list: UUID())]
        XCTAssertNil(Learned.minutes(task: "Cold shower", planned: 5, listID: list, runs: runs))
        // A third one (name typed differently): middle of 400, 410, 500 = 410 s → 7 min (rounded up).
        runs.append(run(6, 500, name: "  cold SHOWER "))
        XCTAssertEqual(Learned.minutes(task: "Cold shower", planned: 5, listID: list, runs: runs), 7)
        // Only the newest 5 count: two very long old ones change nothing.
        runs += [run(7, 360), run(8, 380), run(20, 3000), run(21, 3000)]
        XCTAssertEqual(Learned.minutes(task: "Cold shower", planned: 5, listID: list, runs: runs), 7)
        // Already planned at 7: nothing to tell.
        XCTAssertNil(Learned.minutes(task: "Cold shower", planned: 7, listID: list, runs: runs))
        // An even count takes the mean of the two middle ones: 60, 61, 300, 301 → 180.5 s → 4 min.
        let even = [run(1, 60), run(2, 61), run(3, 300), run(4, 301)]
        XCTAssertEqual(Learned.minutes(task: "Cold shower", planned: 5, listID: list, runs: even), 4)
    }
}
