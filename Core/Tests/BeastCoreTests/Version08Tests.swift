import XCTest
@testable import BeastCore

/// 0.8: the Spotify link rule and the archive rules. Invented lists and ids only.
final class Version08Tests: XCTestCase {
    private let id = "3Zk9QpL7mN2xYt5RbVc8Wd"   // 22 invented letters and digits

    func testSpotifyLink() {
        let uri = "spotify:playlist:" + id
        XCTAssertEqual(SpotifyLink.playlistURI(from: "https://open.spotify.com/playlist/\(id)?si=abc123"), uri)
        XCTAssertEqual(SpotifyLink.playlistURI(from: "  https://open.spotify.com/intl-de/playlist/\(id)\n"), uri)
        XCTAssertEqual(SpotifyLink.playlistURI(from: uri), uri)
        XCTAssertEqual(SpotifyLink.playlistURI(from: "spotify:user:someone:playlist:" + id), uri)
        // Still being typed, a song, an album, another site, plain words, something tacked on.
        XCTAssertNil(SpotifyLink.playlistURI(from: "https://open.spotify.com/playlist/" + id.dropLast()))
        XCTAssertNil(SpotifyLink.playlistURI(from: "https://open.spotify.com/playlist/\(id)x"))
        XCTAssertNil(SpotifyLink.playlistURI(from: "https://open.spotify.com/track/\(id)"))
        XCTAssertNil(SpotifyLink.playlistURI(from: "spotify:album:" + id))
        XCTAssertNil(SpotifyLink.playlistURI(from: "https://example.com/playlist/\(id)"))
        XCTAssertNil(SpotifyLink.playlistURI(from: "Morning power"))
        // Words around the link, as Spotify's Share text has them; whatever is tacked on never comes along.
        XCTAssertEqual(SpotifyLink.playlistURI(from: "Listen to Deep focus on Spotify: https://open.spotify.com/playlist/\(id)?si=abc&pt=1 — enjoy!"), uri)
        XCTAssertEqual(SpotifyLink.playlistURI(from: "<a href=\"https://open.spotify.com/playlist/\(id)\">"), uri)
        XCTAssertEqual(SpotifyLink.playlistURI(from: uri + "\" & quit"), uri)
        XCTAssertNil(SpotifyLink.playlistURI(from: "https://notopen.spotify.com/playlist/\(id)"))
        XCTAssertNil(SpotifyLink.playlistURI(from: "Listen: https://open.spotify.com/album/\(id) now"))
        // Short share links must be followed; a full link in the text wins.
        XCTAssertEqual(SpotifyLink.shortLink(in: "Here: https://spotify.link/AbC123xyz ok")?.absoluteString, "https://spotify.link/AbC123xyz")
        XCTAssertEqual(SpotifyLink.shortLink(in: "https://spotify.app.link/AbC123xyz?_p=1")?.absoluteString, "https://spotify.app.link/AbC123xyz")
        XCTAssertNil(SpotifyLink.shortLink(in: "https://open.spotify.com/playlist/\(id) https://spotify.link/AbC123xyz"))
        XCTAssertNil(SpotifyLink.shortLink(in: "http://spotify.link.example.com/x"))
        XCTAssertNil(SpotifyLink.shortLink(in: "Morning power"))
        XCTAssertNil(SpotifyLink.playlistURI(from: ""))
        XCTAssertTrue(SpotifyLink.isPlaylistURI(uri))
        XCTAssertFalse(SpotifyLink.isPlaylistURI("Morning power"))
        XCTAssertEqual(SpotifyLink.webURL(of: uri)?.absoluteString, "https://open.spotify.com/playlist/" + id)
    }

    func testOldMusicNameIsReadAsNone() throws {
        let uuid = UUID().uuidString
        let old = try JSONDecoder.app.decode(BeastList.self, from: Data(#"{"id":"\#(uuid)","name":"Desk","playlist":"Morning power","playlistName":"x"}"#.utf8))
        XCTAssertEqual(old.playlist, ""); XCTAssertEqual(old.playlistName, ""); XCTAssertNil(old.archivedAt)
        var list = BeastList(name: "Desk", playlist: "spotify:playlist:" + id, playlistName: "Deep focus", archivedAt: Date(timeIntervalSince1970: 1_800_000_000))
        list.changedAt = Date(timeIntervalSince1970: 1_800_000_000)
        let back = try JSONDecoder.app.decode(BeastList.self, from: JSONEncoder.line.encode(list))
        XCTAssertEqual(back, list)
        XCTAssertEqual(AppData.currentFormat, 4)
    }

    func testArchive() {
        let c = Schedule.calendar()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        var lists = (0..<7).map { BeastList(name: "List \($0)", tasks: [BeastTask(name: "a")], startMinute: 420, weekdays: [1, 2, 3, 4, 5, 6, 7], order: $0) }
        var data = AppData(lists: lists)
        XCTAssertTrue(data.isFull)
        // Archived: off the front page, not one of the seven, never scheduled.
        lists[2].archivedAt = now
        data = AppData(lists: lists)
        XCTAssertEqual(data.liveLists.count, 6); XCTAssertFalse(data.isFull)
        XCTAssertEqual(data.archivedLists.map(\.name), ["List 2"])
        XCTAssertNil(Schedule.nextStart(lists[2], after: now, c))
        XCTAssertTrue(Schedule.comingStarts(lists[2], after: now, count: 3, c).isEmpty)
        XCTAssertNotNil(Schedule.nextStart(lists[3], after: now, c))
        // Seven on the front page again: the archived one cannot come back.
        data.lists.append(BeastList(name: "List 7", order: 7))
        XCTAssertTrue(data.isFull); XCTAssertEqual(data.archivedLists.count, 1)
        // A removed archived list is in neither row; the newer change wins a merge.
        var gone = lists[2]; gone.removedAt = now.addingTimeInterval(5); gone.changedAt = now.addingTimeInterval(5)
        var other = data; other.lists[2] = gone
        XCTAssertTrue(AppData.merged(data, other).archivedLists.isEmpty)
    }
}
