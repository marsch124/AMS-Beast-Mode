import XCTest
@testable import BeastCore

/// The rules that keep the lists safe: two copies become one, a record this version cannot read is kept, a restore holds.
/// Invented lists only.
final class StoreRulesTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_796_000_000)
    let listID = UUID()
    func list(_ name: String, at: Date, removed: Date? = nil) -> BeastList {
        BeastList(id: listID, name: name, tasks: [BeastTask(id: UUID(uuidString: "5A3B1E00-0000-4000-8000-000000000001")!, name: "Sort", minutes: 10)],
                  changedAt: at, removedAt: removed)
    }

    func testMergeNewerWinsTombstoneWinsTieIsTheSameBothWays() {
        let old = AppData(lists: [list("Desk", at: t0)])
        let new = AppData(lists: [list("Desk clear-out", at: t0.addingTimeInterval(1))])
        XCTAssertEqual(AppData.merged(old, new).lists.map(\.name), ["Desk clear-out"])
        XCTAssertEqual(AppData.merged(new, old).lists.map(\.name), ["Desk clear-out"])

        // Removed later on one device: the removal holds whichever side is read first; the record stays as a tombstone.
        let gone = AppData(lists: [list("Desk", at: t0.addingTimeInterval(2), removed: t0.addingTimeInterval(2))])
        for m in [AppData.merged(new, gone), AppData.merged(gone, new)] {
            XCTAssertEqual(m.lists.count, 1)
            XCTAssertTrue(m.liveLists.isEmpty)
        }
        // The very same moment, two versions: both devices settle on the same one — and a removal beats a change.
        let x = AppData(lists: [list("Alpha", at: t0)]), y = AppData(lists: [list("Beta", at: t0)])
        XCTAssertEqual(AppData.merged(x, y), AppData.merged(y, x))
        let z = AppData(lists: [list("Alpha", at: t0, removed: t0)])
        XCTAssertTrue(AppData.merged(x, z).liveLists.isEmpty)
        XCTAssertTrue(AppData.merged(z, x).liveLists.isEmpty)
        // A record only one side knows is kept.
        let other = AppData(lists: [BeastList(name: "Garage raid", changedAt: t0)], runs: Sample.data.runs)
        XCTAssertEqual(AppData.merged(x, other).liveLists.count, 2)
        XCTAssertEqual(AppData.merged(x, other).liveRuns.count, 2)
    }

    func testUnreadableRecordIsKeptAndMissingFieldGetsItsDefault() throws {
        // The second list has words where the colour number belongs; the third has only an id and a name.
        let file = """
        {"format":1,"lists":[
          {"id":"5A3B1E00-0000-4000-8000-000000000001","name":"Inbox zero","paint":2,"changedAt":"2026-12-01T07:00:00.250Z"},
          {"id":"5A3B1E00-0000-4000-8000-000000000002","name":"KeepMe","paint":"blue","fromTheFuture":[1,2.5,true]},
          {"id":"5A3B1E00-0000-4000-8000-000000000003","name":"Garage raid"}
        ],"runs":"not a list"}
        """
        let data = try JSONDecoder.app.decode(AppData.self, from: Data(file.utf8))
        XCTAssertEqual(data.lists.map(\.name), ["Inbox zero", "Garage raid"])
        XCTAssertEqual(data.unreadableCount, 2)
        XCTAssertFalse(data.holdsNothing)
        let bare = data.lists[1]
        XCTAssertEqual(bare.everyWeeks, 1); XCTAssertTrue(bare.reminders); XCTAssertFalse(bare.inCalendar)
        XCTAssertEqual(bare.tasks, []); XCTAssertNil(bare.startMinute); XCTAssertEqual(bare.changedAt, .distantPast)

        // Written and read again: the odd record is still there, word for word, and nothing else moved.
        let written = try JSONEncoder.app.encode(data)
        let text = String(decoding: written, as: UTF8.self)
        XCTAssertTrue(text.contains("KeepMe")); XCTAssertTrue(text.contains("\"blue\"")); XCTAssertTrue(text.contains("fromTheFuture"))
        XCTAssertTrue(text.contains("not a list"))
        let again = try JSONDecoder.app.decode(AppData.self, from: written)
        XCTAssertEqual(again, data)
        // Merging never drops or doubles it.
        XCTAssertEqual(AppData.merged(data, again).unreadableCount, 2)

        // The sample survives the file unchanged (millisecond moments, every field).
        let sample = Sample.data(now: t0)
        XCTAssertEqual(try JSONDecoder.app.decode(AppData.self, from: JSONEncoder.app.encode(sample)), sample)
        XCTAssertEqual(sample.liveLists.map(\.totalMinutes), [45, 30, 25, 90])
        XCTAssertEqual(sample.liveRuns.map(\.skippedCount), [0, 1])
    }

    func testRestoreIsStampedNowSoItHoldsOnEveryDevice() {
        let copy = AppData(lists: [list("Desk", at: t0)])
        // Since the copy: the list was renamed, and another list was added.
        let added = BeastList(name: "Added by mistake", changedAt: t0.addingTimeInterval(50))
        let current = AppData(lists: [list("WRONG", at: t0.addingTimeInterval(60)), added])
        let now = t0.addingTimeInterval(100)
        let r = DataGuard.restored(copy: copy, current: current, now: now)
        XCTAssertEqual(r.broughtBack, 1); XCTAssertEqual(r.removed, 1)
        XCTAssertEqual(r.data.liveLists.map(\.name), ["Desk"])
        XCTAssertTrue(r.data.lists.allSatisfy { $0.changedAt == now })
        // Another device still holds the newer wrong version and the mistake: the restore wins on both.
        let merged = AppData.merged(current, r.data)
        XCTAssertEqual(merged.liveLists.map(\.name), ["Desk"])
        XCTAssertEqual(merged.lists.first { $0.id == added.id }?.removedAt, now)

        // A removed list loses its words 30 days later; the tombstone stays, and a second pass changes nothing.
        let old = AppData(lists: [list("Old words", at: t0, removed: t0)])
        let blank = DataGuard.blankOldTombstones(old, now: t0.addingTimeInterval(31 * 86_400))
        XCTAssertTrue(blank.changed); XCTAssertEqual(blank.data.lists.first?.name, ""); XCTAssertEqual(blank.data.lists.first?.removedAt, t0)
        XCTAssertFalse(DataGuard.blankOldTombstones(blank.data, now: t0.addingTimeInterval(40 * 86_400)).changed)
        XCTAssertFalse(DataGuard.blankOldTombstones(old, now: t0.addingTimeInterval(86_400)).changed)
    }
}
