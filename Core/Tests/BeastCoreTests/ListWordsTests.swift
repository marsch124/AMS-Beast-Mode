import XCTest
@testable import BeastCore

/// 0.7: words → a new list. Invented lists only.
final class ListWordsTests: XCTestCase {
    func pairs(_ d: ListDraft) -> [String] { d.items.map { "\($0.name) \($0.minutes)" } }

    func testSpeechWithoutPunctuationFindsNameAndMinutes() {
        let d = ListWords.fromSpeech("Morning list make the bed 3 minutes cold shower five minutes plan the day ten minutes")
        XCTAssertEqual(d.name, "Morning")
        XCTAssertEqual(pairs(d), ["Make the bed 3", "Cold shower 5", "Plan the day 10"])
        XCTAssertEqual(ListWords.fromSpeech("Morning attack list make the bed 3 minutes").name, "Morning attack")
    }

    func testSpeechSplitsAtThenAndUsesTheDefault() {
        let d = ListWords.fromSpeech("make the bed, then push-ups for 5 minutes, then coffee")
        XCTAssertEqual(d.name, "")
        XCTAssertEqual(pairs(d), ["Make the bed 5", "Push-ups 5", "Coffee 5"])
        XCTAssertEqual(pairs(ListWords.fromSpeech("okay um first stretch and then plan the next day after that coffee")),
                       ["Stretch 5", "Plan the next day 5", "Coffee 5"])
    }

    func testSpeechListCalledAndSpokenTimes() {
        let d = ListWords.fromSpeech("New list called Garage raid. Sweep the floor for half an hour. Hang the tools twenty five minutes.")
        XCTAssertEqual(d.name, "Garage raid")
        XCTAssertEqual(pairs(d), ["Sweep the floor 30", "Hang the tools 25"])
        let t = ListWords.fromSpeech("Plank a minute. Read an hour. Tidy quarter of an hour. Walk an hour and a half. Nap for 3 hours")
        XCTAssertEqual(t.items.map(\.minutes), [1, 60, 15, 90, 120])
        // Minutes said after a comma belong to the task before.
        XCTAssertEqual(pairs(ListWords.fromSpeech("Morning list. Make the bed, 3 minutes. Push-ups, 5 minutes.")), ["Make the bed 3", "Push-ups 5"])
    }

    func testSpeechEmptyAndTooMany() {
        XCTAssertEqual(ListWords.fromSpeech(""), ListDraft())
        XCTAssertEqual(ListWords.fromSpeech("  um, okay. "), ListDraft())
        let nine = (1...9).map { "task \($0)" }.joined(separator: ", ")
        let d = ListWords.fromSpeech(nine)
        XCTAssertEqual(d.items.count, 7)
        XCTAssertEqual(d.leftOut, 2)
    }

    func testLinesStripMarksAndReadMinutes() {
        let d = ListWords.fromLines(["1. Make bed 5", "2) Stretch – 5 min", "- Sweep (10m)", "• 5 min read", "[ ] Garage 1h",
                                    "[x] Tools 1.5 h", "☐ Call 200", "• Extra"])
        XCTAssertEqual(d.name, "")
        XCTAssertEqual(pairs(d), ["Make bed 5", "Stretch 5", "Sweep 10", "Read 5", "Garage 60", "Tools 90", "Call 200 5"])
        XCTAssertEqual(d.leftOut, 1)
        XCTAssertEqual(pairs(ListWords.fromLines(["○ Plan the day 12", "□ Water plants", "* Read chapter 200"])),
                       ["Plan the day 12", "Water plants 5", "Read chapter 200 5"])
    }

    func testLinesFindTheNameAndDropScraps() {
        XCTAssertEqual(ListWords.fromLines(["Garage raid:", "Sweep 30", "x", "", "7"]).name, "Garage raid")
        XCTAssertEqual(pairs(ListWords.fromLines(["Garage raid:", "Sweep 30", "x", "", "7"])), ["Sweep 30"])
        let caps = ListWords.fromLines(["MORNING", "Make bed 3", "Stretch"])
        XCTAssertEqual(caps.name, "Morning")
        XCTAssertEqual(caps.items.count, 2)
        // Capitals on more than one line: no name. A single line in capitals: a task.
        XCTAssertEqual(ListWords.fromLines(["MAKE BED", "STRETCH"]).name, "")
        XCTAssertEqual(ListWords.fromLines(["MORNING"]).items.map(\.name), ["MORNING"])
    }

    func testStrangeNumbersNeverCrashAndStayInRange() {
        let huge = String(repeating: "9", count: 25) + "m"
        let drafts = [
            ListWords.fromSpeech("Sweep infinity minutes"), ListWords.fromLines(["Sweep infinity minutes"]),
            ListWords.fromSpeech("Sweep " + huge), ListWords.fromLines(["Sweep " + huge]),
            ListWords.fromSpeech("Nap nan h"), ListWords.fromLines(["Nap nan h"]),
        ]
        for d in drafts { for item in d.items { XCTAssertTrue((1...120).contains(item.minutes), "\(item)") } }
        XCTAssertEqual(ListWords.fromLines(["Sweep " + huge]).items.first?.minutes, 120)
    }
}
