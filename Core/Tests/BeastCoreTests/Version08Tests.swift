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

    /// 0.9: a list set for one day with a time moves to Archived after a finished run; a list without a start
    /// time, a repeating one, or a run cut short, does not.
    func testArchiveAfterRun() {
        let once = BeastList(name: "Before a trip", tasks: [BeastTask(name: "Pack")], startMinute: 600, day: "2026-12-20")
        let noTime = BeastList(name: "Desk raid", tasks: [BeastTask(name: "Clear")])
        let weekly = BeastList(name: "Morning attack", tasks: [BeastTask(name: "Bed")], weekdays: [1, 3])
        let monthly = BeastList(name: "Garage raid", tasks: [BeastTask(name: "Sweep")], monthDay: 1)
        XCTAssertTrue(ArchiveRule.afterRun(once, completed: true, startedOn: "2026-12-20"))
        XCTAssertTrue(ArchiveRule.afterRun(once, completed: true, startedOn: "2027-01-02"))     // run late: still done
        XCTAssertFalse(ArchiveRule.afterRun(once, completed: true, startedOn: "2026-12-19"))    // a try-out before its day
        XCTAssertFalse(ArchiveRule.afterRun(noTime, completed: true, startedOn: "2026-12-20"))  // started by hand: stays
        XCTAssertFalse(ArchiveRule.afterRun(once, completed: false, startedOn: "2026-12-20"))   // ended with End
        XCTAssertFalse(ArchiveRule.afterRun(weekly, completed: true, startedOn: "2026-12-20"))
        XCTAssertFalse(ArchiveRule.afterRun(monthly, completed: true, startedOn: "2026-12-20"))
        var gone = once; gone.archivedAt = Date()
        XCTAssertFalse(ArchiveRule.afterRun(gone, completed: true, startedOn: "2026-12-20"))
    }

    /// 0.10: Run again sets the next possible day — today while the time is ahead, else tomorrow.
    func testRunAgainNextDay() {
        let c = Schedule.calendar(TimeZone(identifier: "Europe/Stockholm")!)
        let now = Schedule.date(day: "2026-12-31", minute: 18 * 60, c)!   // 31 Dec, 18:00
        XCTAssertEqual(ArchiveRule.nextDay(minute: 18 * 60 + 1, now: now, c), "2026-12-31")
        XCTAssertEqual(ArchiveRule.nextDay(minute: 18 * 60, now: now, c), "2027-01-01")      // that minute is not ahead any more
        XCTAssertEqual(ArchiveRule.nextDay(minute: 7 * 60, now: now, c), "2027-01-01")
        var once = BeastList(name: "Trip prep", tasks: [BeastTask(name: "Pack the bag", minutes: 10)])
        once.startMinute = 420; once.day = "2026-12-20"
        XCTAssertFalse(ArchiveRule.canRunAgain(once))          // not archived
        once.archivedAt = now
        XCTAssertTrue(ArchiveRule.canRunAgain(once))
        var byHand = once; byHand.startMinute = nil; byHand.day = nil
        XCTAssertFalse(ArchiveRule.canRunAgain(byHand))
        var weekly = once; weekly.day = nil; weekly.weekdays = [1]
        XCTAssertFalse(ArchiveRule.canRunAgain(weekly))
    }

    /// 0.9: the now-playing line shows only while this run's own music plays.
    func testNowPlayingLine() {
        let list = "spotify:playlist:" + id
        func line(_ track: String? = "Iron Morning", _ artist: String? = "The Invented Band", started: Bool = true, runPaused: Bool = false,
                  spotifyPaused: Bool = false, context: String? = nil) -> String? {
            NowPlayingRule.line(track: track, artist: artist, musicStarted: started, runPaused: runPaused, spotifyPaused: spotifyPaused,
                                context: context, playlist: list)
        }
        XCTAssertEqual(line(), "Iron Morning · The Invented Band")
        XCTAssertEqual(line(context: list), "Iron Morning · The Invented Band")
        XCTAssertEqual(line("Iron\nMorning ", ""), "Iron Morning")
        XCTAssertNil(line(started: false)); XCTAssertNil(line(runPaused: true)); XCTAssertNil(line(spotifyPaused: true))
        XCTAssertNil(line(nil)); XCTAssertNil(line("  "))
        XCTAssertNil(line(context: "spotify:album:" + id))    // other music than the list's playlist
        // 0.11: Music off for this run — no line, and the list's Pause/Resume leave Spotify alone.
        XCTAssertNil(NowPlayingRule.line(track: "Iron Morning", artist: "The Invented Band", musicStarted: true, runPaused: false,
                                         spotifyPaused: false, context: nil, playlist: list, musicOff: true))
        XCTAssertTrue(MusicOffRule.followsThePause(musicIsOurs: true, musicOff: false))
        XCTAssertFalse(MusicOffRule.followsThePause(musicIsOurs: true, musicOff: true))
        XCTAssertFalse(MusicOffRule.followsThePause(musicIsOurs: false, musicOff: false))
        XCTAssertTrue(MusicOffRule.playsAtOnce(runPaused: false)); XCTAssertFalse(MusicOffRule.playsAtOnce(runPaused: true))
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
