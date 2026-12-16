import XCTest
@testable import BeastCore

/// 0.7 sound lane: background sounds (pick 4), call-outs (pick 12), voice commands (pick 10).
final class SoundRulesTests: XCTestCase {
    func testEachBackgroundSoundIsAQuietWholeLoop() {
        XCTAssertNil(BackSounds.samples(.none))
        for sound in BackSound.allCases where sound != .none {
            guard let s = BackSounds.samples(sound) else { return XCTFail("\(sound) has no samples") }
            let seconds = Double(s.count) / Double(BackSounds.sampleRate)
            XCTAssertTrue((8...12).contains(seconds), "\(sound) loop is \(seconds) s")
            let top = s.map { abs(Int($0)) }.max() ?? 0
            XCTAssertGreaterThan(top, 10_000, "\(sound) is not silent")
            XCTAssertLessThan(top, Int(Int16.max), "\(sound) never clips")
            // Where the end runs into the start, the step is no bigger than the biggest step inside the loop.
            // ("a jump" = more than three times the usual step from one sample to the next).
            var inside = 0, total = 0
            for i in 1..<s.count { let d = abs(Int(s[i]) - Int(s[i - 1])); inside = max(inside, d); total += d }
            let seam = abs(Int(s[0]) - Int(s[s.count - 1]))
            XCTAssertLessThanOrEqual(seam, inside, "\(sound) jumps at the loop's seam")
            XCTAssertLessThanOrEqual(seam, max(3 * total / (s.count - 1), 50), "\(sound) jumps at the loop's seam")
        }
        // Whole beats: drums 16 beats at 100 a minute; clock an even number of seconds.
        XCTAssertEqual(BackSounds.samples(.drums)?.count, 16 * Int(0.6 * Double(BackSounds.sampleRate)))
        XCTAssertEqual((BackSounds.samples(.clock)?.count ?? 0) % (2 * BackSounds.sampleRate), 0)
        XCTAssertEqual(String(decoding: BackSounds.wav(.rain)!.prefix(4), as: UTF8.self), "RIFF")
    }

    func testCallOutsComeOnceAtTheRightMoment() {
        // A 10-minute task: halfway at 5:00, one minute left at 9:00.
        XCTAssertNil(CallOutRule.due(planned: 600, elapsed: 299, said: []))
        XCTAssertEqual(CallOutRule.due(planned: 600, elapsed: 300, said: []), .halfway)
        XCTAssertNil(CallOutRule.due(planned: 600, elapsed: 301, said: [.halfway]))
        XCTAssertEqual(CallOutRule.due(planned: 600, elapsed: 540, said: [.halfway]), .oneMinute)
        XCTAssertNil(CallOutRule.due(planned: 600, elapsed: 545, said: [.halfway, .oneMinute]))
        XCTAssertNil(CallOutRule.due(planned: 600, elapsed: 600, said: [.halfway]), "nothing once the time is up")
        XCTAssertNil(CallOutRule.due(planned: 600, elapsed: 640, said: []), "nothing over its time")
        // Short tasks: 3 minutes gets only "one minute left"; 2 minutes gets nothing.
        XCTAssertNil(CallOutRule.due(planned: 180, elapsed: 90, said: []))
        XCTAssertEqual(CallOutRule.due(planned: 180, elapsed: 120, said: []), .oneMinute)
        XCTAssertNil(CallOutRule.due(planned: 120, elapsed: 60, said: []))
        // Too late (the phone woke up long after): not said.
        XCTAssertNil(CallOutRule.due(planned: 600, elapsed: 330, said: []))
        // Both at once (a late wake-up near the end): only "one minute left".
        XCTAssertEqual(CallOutRule.due(planned: 240, elapsed: 180, said: []), .oneMinute)
        // "+1 MIN" with 30 s left: more than a minute left again, so "one minute left" can come once more.
        var said: Set<CallOut> = [.halfway, .oneMinute]
        said = CallOutRule.kept(planned: 360, elapsed: 270, said: said)
        XCTAssertEqual(said, [.halfway])
        XCTAssertNil(CallOutRule.due(planned: 360, elapsed: 290, said: said))
        XCTAssertEqual(CallOutRule.due(planned: 360, elapsed: 300, said: said), .oneMinute)
        XCTAssertEqual(CallOutRule.kept(planned: 360, elapsed: 310, said: [.oneMinute]), [.oneMinute])
    }

    func testVoiceCommandsNeedTheWakeWord() {
        typealias C = VoiceWords.Command
        let heard: [(String, C?)] = [
            ("Beast, done", .done), ("beast finished", .done), ("Beast next one", .done),
            ("Beast, skip", .skip), ("Beast, skip this", .skip),
            ("Beast, one more minute", .addMinute), ("beast another minute", .addMinute),
            ("Beast more time", .addMinute), ("Beast, add a minute", .addMinute), ("Beast 1 more minute", .addMinute),
            ("Beast, pause", .pause), ("beast wait", .pause),
            ("Beast, continue", .resume), ("Beast resume", .resume), ("Beast go on", .resume),
            ("Bees done", .done), ("beat skip", .skip), ("Beasts, pause", .pause),
            ("the best is done", nil), ("the best thing I've ever done", nil), ("best done", .done),
            ("Best, one more minute", .addMinute), ("Beast done, the best", .done),
            ("I stop when I'm done", nil), ("done", nil), ("skip", nil), ("Beast", nil), ("Beast, hello", nil),
            ("Beast, I really really think that we are almost done", nil),
            ("Beast and then a few more words here, all of them, done", nil),
            ("Beast done and then beast", nil),   // only the last wake word counts
            ("Beast pause beast continue", .resume),
        ]
        for (text, want) in heard { XCTAssertEqual(VoiceWords.command(in: text), want, text) }
    }
}
