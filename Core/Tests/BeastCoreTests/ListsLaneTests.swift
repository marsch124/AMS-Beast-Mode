import XCTest
@testable import BeastCore

final class ListsLaneTests: XCTestCase {
    func testStarters() {
        XCTAssertEqual(Starters.all.count, 6)
        for d in Starters.all { XCTAssertTrue((4...7).contains(d.items.count)); XCTAssertEqual(d.leftOut, 0) }
    }

    func testParagonToday() {
        let good = #"{"items":[{"title":"Call Sam","noteTitle":"Work","dueText":"today","x":1},{"title":"  Pay bill "}],"other":3}"#
        let a = ParagonToday.parse(Data(good.utf8))
        XCTAssertEqual(a?.map(\.title), ["Call Sam", "Pay bill"])
        XCTAssertEqual(a?.first?.note, "Work")
        XCTAssertEqual(ParagonToday.parse(Data(#"{"items":[]}"#.utf8))?.count, 0)
        XCTAssertNil(ParagonToday.parse(Data("garbage".utf8)))
    }

    func testListShare() {
        var list = BeastList(name: "Morning attack", paint: 3, tasks: [BeastTask(name: "Make the bed", minutes: 3)])
        list.sound = "rain"; list.hard = true; list.playlist = "secret"
        let data = ListShare.encode(list)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("secret"))
        let r = ListShare.decode(data)
        XCTAssertEqual(r?.draft.name, "Morning attack"); XCTAssertEqual(r?.paint, 3)
        XCTAssertEqual(r?.sound, "rain"); XCTAssertEqual(r?.hard, true)
        XCTAssertNil(ListShare.decode(Data("nope".utf8)))
        XCTAssertNil(ListShare.decode(Data(#"{"beastlist":2,"tasks":[{"name":"a"}]}"#.utf8)))
        XCTAssertNil(ListShare.decode(Data(#"{"beastlist":1,"tasks":[]}"#.utf8)))
        XCTAssertNil(ListShare.decode(Data(repeating: 32, count: 20_001)))
        let many = (1...12).map { #"{"name":"t\#($0)","minutes":4}"# }.joined(separator: ",")
        let big = ListShare.decode(Data(#"{"beastlist":1,"name":"\#(String(repeating: "x", count: 5000))","sound":"zzz","paint":99,"tasks":[\#(many)]}"#.utf8))
        XCTAssertEqual(big?.draft.items.count, 7); XCTAssertEqual(big?.draft.name.count, 60)
        XCTAssertEqual(big?.sound, ""); XCTAssertEqual(big?.paint, 6)
        XCTAssertTrue(ListShare.text(list).hasSuffix("From Beast Mode"))
    }
}
