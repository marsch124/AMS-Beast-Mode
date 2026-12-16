import SwiftUI
import BeastCore

/// The list's music: a Spotify playlist that starts with the list, pauses with it and stops at the end (0.8;
/// 0.7 used Apple Music). iPhone: Spotify's own kit (`SpotifyRemote`). Mac: the Spotify app, asked by AppleScript.
/// Only music THIS run started is ever paused or played again. Trouble is never silent: a line on the run screen,
/// or — once the run is over — on the front page. Never anything in a test or picture run.
@MainActor
final class Music: ObservableObject, RunListener {
    static let shared = Music()
    private init() {}

    /// A plain line for the run screen when the music could not start, pause or play on; nil = nothing to say.
    @Published private(set) var problem: String?
    /// The run screen offers "Play music" next to that line.
    @Published private(set) var canRetry = false
    /// Something went wrong after the run was over (the music could not be stopped): the front page shows it until OK.
    @Published var leftOver: String?

    /// 0.9: "song · artist" while THIS run's Spotify music plays; nil = no line. iPhone: Spotify tells it through
    /// the link while that is up (no link, no line). Mac: asked every 5 seconds. Pictures: an invented song.
    @Published private(set) var nowPlaying: String? = Prefs.quiet && RunMode.has("nowPlaying") ? "Iron Morning · The Invented Band" : nil

    /// The run that is running now.
    private var currentRun: UUID?
    private var uri = ""
    /// Spotify was asked to play for this run (so Pause and End may pause it).
    private var opened: UUID?
    /// This run's music REALLY started (Spotify answered yes / the Mac's Spotify says it plays). Kept on this
    /// device, so it is still known after the app was closed in the middle of a run.
    private var played: UUID? {
        didSet { if let played { UserDefaults.standard.set(played.uuidString, forKey: Self.playedKey) } else { UserDefaults.standard.removeObject(forKey: Self.playedKey) } }
    }
    private static let playedKey = "musicPlayedForRun"

    /// 0.11: "Music off" — this run's music was switched off on the run screen. Until "Music on" (or the end)
    /// the list's Pause and Resume leave Spotify alone, and no song line shows. Kept on this device with the
    /// run it is for, so it is still known after the app was closed in the middle of the run.
    @Published private(set) var isOff = false {
        didSet {
            if isOff, let id = currentRun { UserDefaults.standard.set(id.uuidString, forKey: Self.offKey) }
            else { UserDefaults.standard.removeObject(forKey: Self.offKey) }
        }
    }
    private static let offKey = "musicOffForRun"
    /// Music on was pressed while the list is paused: "Music starts when the list goes on." shows until it does.
    @Published private(set) var waitsForList = false

    /// Music off: Spotify is paused and stays so for the rest of this run. (Pictures and tests: only the switch.)
    func turnOff() {
        guard let id = currentRun, !isOff else { return }
        if Prefs.quiet { isOff = true; return }
        guard owns(id), nowPlaying != nil else { return }   // offered only while the song line shows
        ask = nil   // a start still being asked (Play music a moment ago) must not bring the music back
        isOff = true
        hideNowPlaying()
        MusicBox.pause(for: id)
    }

    /// Music on: it plays on from where it was — at once, or (the list is paused) when the list goes on.
    func turnOn() {
        guard let id = currentRun, isOff else { return }
        isOff = false
        // The list is paused: the music waits for it, and the run screen says so.
        guard MusicOffRule.playsAtOnce(runPaused: wasPaused) else { waitsForList = Prefs.quiet || owns(id); return }
        guard !Prefs.quiet, owns(id) else { return }
        MusicBox.resume(for: id)
        #if os(macOS)
        askNowPlaying(for: id, after: 1_200_000_000)
        #endif
    }
    private var wasPaused = false
    /// The start was due while the list was paused: it starts when the list goes on.
    private var startOnResume = false
    /// The asking that is out now; a newer one (a new run, Play music) takes over, and the older one's answer is dropped.
    private var ask: UUID?
    private var askedAt = Date.distantPast

    private func owns(_ id: UUID) -> Bool { opened == id || played == id }

    // MARK: Now playing (0.9)

    /// What Spotify plays now. Shown only while this run's music really plays: the run is on and not paused, its
    /// music has started, Spotify is not paused, and (where Spotify tells it) it still plays this list's playlist.
    func spotifyPlays(track: String?, artist: String?, paused: Bool, context: String?) {
        guard !Prefs.quiet else { return }
        // When it shows and what it says is a rule of its own (BeastCore, tested).
        let line = NowPlayingRule.line(track: track, artist: artist, musicStarted: currentRun != nil && played == currentRun,
                                       runPaused: wasPaused, spotifyPaused: paused, context: context, playlist: uri, musicOff: isOff)
        if line != nil, problem == Self.endedLine { problem = nil }   // music plays after all: the line was wrong, or is over
        if nowPlaying != line { nowPlaying = line }
    }

    /// 0.10: "Next song" — only while the song line shows. Pictures and tests never touch Spotify.
    func nextSong() {
        guard !Prefs.quiet, let id = currentRun, nowPlaying != nil, problem == nil else { return }
        MusicBox.next(for: id)
    }

    /// Spotify's answer to Next song. Yes: the new song is asked for. No: the trouble line, for 6 seconds
    /// (nothing is broken — the music plays on — so the song line comes back by itself).
    func nextAnswered(ok: Bool, why: String? = nil, for run: UUID) {
        guard run == currentRun else { return }
        if ok {
            #if os(macOS)
            askNowPlaying(for: run, after: 700_000_000)
            #endif
            return
        }
        let line = why ?? "Spotify did not skip to the next song."
        problem = line; canRetry = false
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            if let self, self.currentRun == run, self.problem == line { self.problem = nil }
        }
    }

    /// After Next song nothing plays any more: the last song of the playlist was skipped. Said plainly; the line
    /// stays (it is true until the run ends or is paused and resumed). Not while the run itself is paused.
    func playlistEnded(for run: UUID) {
        guard run == currentRun, !wasPaused, !isOff, problem == nil else { return }
        if nowPlaying != nil { nowPlaying = nil }
        problem = Self.endedLine; canRetry = false
    }
    private static let endedLine = "The playlist has ended."

    private func hideNowPlaying() { if !Prefs.quiet, nowPlaying != nil { nowPlaying = nil } }

    #if os(macOS)
    private var asker: Task<Void, Never>?
    /// The Mac asks Spotify every 5 seconds while this run is on (nothing is asked while it is paused or its
    /// music has not started). One question at a time, away from the main thread.
    /// Started anew (so it asks at once, not up to 5 seconds later) when the music has started and at Resume —
    /// `after`: a moment for Spotify to get going first.
    private func askNowPlaying(for id: UUID, after: UInt64 = 0) {
        asker?.cancel()
        asker = Task { @MainActor [weak self] in
            if after > 0 { try? await Task.sleep(nanoseconds: after) }
            while !Task.isCancelled, let self, self.currentRun == id {
                if self.played == id, !self.wasPaused, !self.isOff {
                    let now = await MusicBox.nowPlaying()
                    guard !Task.isCancelled, self.currentRun == id else { break }
                    self.spotifyPlays(track: now?.track, artist: now?.artist, paused: now == nil, context: nil)
                } else { self.hideNowPlaying() }
                try? await Task.sleep(nanoseconds: 5_000_000_000)
            }
        }
    }
    #endif

    func runStarted(_ run: ActiveRun) {
        currentRun = run.id
        opened = nil; played = nil; ask = nil; isOff = false; waitsForList = false
        wasPaused = false; startOnResume = false; problem = nil; canRetry = false; leftOver = nil
        uri = run.playlist ?? ""
        // Only a real Spotify playlist is ever handed on (a 0.7 Apple Music name is no music).
        hideNowPlaying()
        guard SpotifyLink.isPlaylistURI(uri), !Prefs.quiet else { uri = ""; return }
        #if os(macOS)
        askNowPlaying(for: run.id)
        #endif
        play(run: run.id, playOn: false)
    }

    /// Starts the playlist (or, `playOn`, lets Spotify play on where it was) and says why when that cannot be.
    private func play(run id: UUID, playOn: Bool) {
        let token = UUID()
        ask = token; askedAt = Date()
        let uri = uri
        Task { @MainActor in
            let outcome = await MusicBox.play(uri, playOn: playOn, for: id) { [weak self] in
                // Asked again right before Spotify is opened: is this still the asking that counts, and the run still on?
                guard let self else { return .gone }
                // A newer asking for the SAME run took over (Play music): this one steps aside and touches nothing.
                if self.ask != token, self.currentRun == id { return .superseded }
                guard self.currentRun == id, let r = AppHandles.runs?.run, r.id == id, !r.isFinished else { return .gone }
                return r.isPaused ? .paused : .go
            }
            // The run ended while Spotify was being asked, and the music started all the same: stop it — unless
            // another run's own music is on by now.
            if self.currentRun != id {
                if outcome == .playing, self.currentRun == nil || self.uri.isEmpty { MusicBox.pause(for: nil) }
                if self.ask == token { self.ask = nil }
                return
            }
            guard self.ask == token else { return }   // a newer asking for this run took over; it decides everything
            self.ask = nil
            switch outcome {
            case .playing:
                self.opened = id; self.problem = nil; self.canRetry = false
                #if os(macOS)
                self.played = id   // the Mac looked: Spotify says it is playing
                self.askNowPlaying(for: id)   // the song line at once
                #endif
                // Paused while Spotify was being asked: follow suit at once.
                let paused = AppHandles.runs?.run.map { $0.id == id && $0.isPaused } ?? false
                self.wasPaused = paused
                if paused { MusicBox.pause(for: id) }
            case .startedThenPaused:
                // The list was paused in the moment Spotify started: Spotify is paused already and counts as this
                // run's music, so Resume plays on from there.
                self.opened = id; self.played = id; self.wasPaused = true; self.problem = nil; self.canRetry = false
            case .superseded:
                break
            case .paused:
                self.startOnResume = true
                self.problem = "The music starts when the list goes on."; self.canRetry = false
            case .gone:
                break
            case .notInstalled:
                self.problem = MusicBox.notInstalled; self.canRetry = false
            case .notAllowed:
                self.problem = MusicBox.notAllowed; self.canRetry = false
            case .failed:
                self.problem = playOn ? "Spotify did not play on." : "Spotify did not start the music."; self.canRetry = true
            }
        }
    }

    /// "Play music" on the run screen: once more. It plays the list's playlist — and only lets Spotify "play on"
    /// when this run's music had really started.
    func retry() {
        guard let id = currentRun, !uri.isEmpty, !Prefs.quiet else { return }
        // One asking is out and still fresh (it waits at most 15 s for the voice, then a few for Spotify).
        if ask != nil, Date().timeIntervalSince(askedAt) < 30 { return }
        problem = nil; canRetry = false; startOnResume = false
        if isOff { isOff = false }   // Play music means: music
        play(run: id, playOn: played == id)
    }

    /// iPhone: Spotify's answer after it was opened. Yes = the music really plays. No = it never started.
    /// `run` is the run Spotify was opened for (remembered across a relaunch): an answer only ever counts for it.
    func spotifyAnswered(_ ok: Bool, why: String? = nil, for run: UUID?) {
        // The answer relaunched the app (or beat the run screen): take the restored run up first, so it is not lost.
        if let run, currentRun != run, let live = AppHandles.runs?.run, live.id == run, !live.isFinished { resume(live) }
        guard let id = currentRun, run == id else {
            // An answer for a run that is over. Yes = its music started after all: stop it, unless another
            // run's own music is on. No = nothing plays and there is nothing to say.
            if ok, run != nil, currentRun == nil || uri.isEmpty { MusicBox.pause(for: nil) }
            return
        }
        if ok {
            // Also a late yes, after "Spotify did not start the music." was already shown: the music is this run's.
            opened = id; played = id
            if !startOnResume { problem = nil; canRetry = false }
            if AppHandles.runs?.run.map({ $0.id == id && $0.isPaused }) ?? false { wasPaused = true; MusicBox.pause(for: id) }
        } else {
            opened = nil
            tell(why ?? MusicBox.notAllowed, canRetry: true, for: id)
        }
    }

    /// Something went wrong with Spotify, for the run it was asked for. That run is on: its line on the run
    /// screen. It is over (also when another run is on by now): the line waits on the front page.
    func tell(_ line: String, canRetry retry: Bool, for run: UUID?) {
        if let run, run == currentRun {
            // While the music is off nothing but Music off's own pause asks Spotify anything: that pause failed,
            // so the music is NOT off — the switch goes back, and the line says what happened.
            if isOff { isOff = false }
            problem = line; canRetry = retry
        } else { leftOver = line }
    }

    /// The run screen is (back) on. A run restored after the app was closed: when its music had really started,
    /// it is this app's music again (Pause, Resume and End control it; nothing is played now). When it had not,
    /// nothing of Spotify is touched, and a line with "Play music" says so. A run this launch started is left alone.
    func resume(_ run: ActiveRun) {
        guard !Prefs.quiet, currentRun != run.id else { return }
        currentRun = run.id
        problem = nil; canRetry = false; ask = nil; startOnResume = false; opened = nil
        waitsForList = false; wasPaused = run.isPaused
        uri = run.playlist ?? ""
        guard SpotifyLink.isPlaylistURI(uri) else { uri = ""; played = nil; isOff = false; return }
        #if os(macOS)
        askNowPlaying(for: run.id)
        #endif
        if UserDefaults.standard.string(forKey: Self.playedKey) == run.id.uuidString {
            played = run.id
            // 0.11: switched off before the app was closed: still off (Music on is offered again).
            isOff = UserDefaults.standard.string(forKey: Self.offKey) == run.id.uuidString
        } else {
            played = nil; isOff = false
            problem = "This list's music is not playing."; canRetry = true
        }
    }

    func runChanged(_ run: ActiveRun) {
        guard currentRun == run.id, run.isPaused != wasPaused else { return }   // +1 min changes nothing here
        wasPaused = run.isPaused
        if waitsForList { waitsForList = false }
        if run.isPaused {
            hideNowPlaying()
            if MusicOffRule.followsThePause(musicIsOurs: owns(run.id), musicOff: isOff) { MusicBox.pause(for: run.id) }
        } else if startOnResume {
            startOnResume = false; problem = nil
            play(run: run.id, playOn: false)
        } else if MusicOffRule.followsThePause(musicIsOurs: owns(run.id), musicOff: isOff) {
            MusicBox.resume(for: run.id)   // iPhone: once Spotify plays on, the song line is asked for afresh
            #if os(macOS)
            askNowPlaying(for: run.id, after: 1_200_000_000)   // the song line right after Resume
            #endif
        }
    }

    func runEnded(_ record: RunRecord, completed: Bool) {
        // 0.11: switched off for this run: Spotify is paused already, and is not touched again at the end
        // (he may have started other music by hand meanwhile).
        let mine = owns(record.id) && !(currentRun == record.id && isOff)
        if currentRun == record.id || owns(record.id) { opened = nil; played = nil }
        if currentRun == record.id { hideNowPlaying() }
        if currentRun == record.id { isOff = false; waitsForList = false; currentRun = nil; problem = nil; canRetry = false; ask = nil; startOnResume = false }
        guard mine else { return }
        opened = nil; played = nil
        MusicBox.pause(for: record.id)   // if that cannot be done, `tell` puts the line on the front page (the run is over)
    }

    /// The app came to the front / went away (iPhone: Spotify's kit lets go while away and links again on return).
    func appActive() {
        #if os(iOS)
        if let id = currentRun, owns(id), !Prefs.quiet { SpotifyRemote.shared.reconnectIfUseful() }
        #endif
    }
    func appAway() {
        #if os(iOS)
        if !Prefs.quiet { SpotifyRemote.shared.disconnect() }
        #endif
    }

    /// Spotify's answer after it was opened (amsbeastmode://spotify-callback). True when the address was Spotify's.
    func handle(_ url: URL) -> Bool {
        #if os(iOS)
        return SpotifyRemote.shared.handle(url)
        #else
        return false
        #endif
    }
}

/// The few things the app does with Spotify, per platform.
enum MusicBox {
    /// What starting the playlist came to. `paused` / `gone`: the list was paused / over by the time Spotify could be asked.
    /// `startedThenPaused`: Spotify had started when the list was paused, and was paused again. `superseded`: a
    /// newer asking for the same run took over.
    enum Outcome: Equatable { case playing, notInstalled, notAllowed, failed, paused, gone, startedThenPaused, superseded }
    /// The last look before Spotify is opened.
    enum Gate { case go, paused, gone, superseded }

    #if os(macOS)
    static let device = "Mac"
    static let notAllowed = "Beast Mode may not control Spotify. Allow it in System Settings › Privacy & Security › Automation."
    #else
    static let device = "iPhone"
    static let notAllowed = "Spotify did not allow Beast Mode to play music."
    #endif
    static var notInstalled: String { "Spotify is not on this \(device), so the music cannot start." }
    static let notPaused = "Spotify could not be paused from here. Pause the music in Spotify."

    /// Is the Spotify app on this device? (Pictures and tests: always yes, and Spotify is never touched.)
    @MainActor static var installed: Bool {
        if Prefs.quiet { return true }
        #if os(macOS)
        return NSWorkspace.shared.urlForApplication(withBundleIdentifier: spotifyID) != nil
        #else
        return SpotifyRemote.shared.installed
        #endif
    }

    #if os(macOS)
    private static let spotifyID = "com.spotify.client"
    private static let app = "application id \"com.spotify.client\""
    /// All AppleScript runs one at a time, away from the main thread (Spotify can take seconds to answer).
    private static let queue = DispatchQueue(label: "beast.music.applescript")
    /// The Mac's "control Spotify" question was answered No (errAEEventNotPermitted).
    private static let notPermitted = -1743

    /// The compiled scripts, by their words. Read and written on `queue` only.
    nonisolated(unsafe) private static var compiled: [String: NSAppleScript] = [:]

    /// Runs a script on the queue: what it gave back, and the error number when it failed.
    private static func run(_ source: String) async -> (result: NSAppleEventDescriptor?, error: Int?) {
        await withCheckedContinuation { (c: CheckedContinuation<(result: NSAppleEventDescriptor?, error: Int?), Never>) in
            queue.async {
                var error: NSDictionary?
                // Each script is compiled once and kept (the song is asked every 5 seconds); only ever touched on this queue.
                var script = compiled[source]
                if script == nil, let fresh = NSAppleScript(source: source), fresh.compileAndReturnError(&error) {
                    if compiled.count >= 12 { compiled.removeAll() }
                    compiled[source] = fresh; script = fresh
                }
                var result = script?.executeAndReturnError(&error)
                if error != nil, compiled[source] != nil {
                    // A kept script can go dead (Spotify was quit and opened again): drop it and run it once, fresh.
                    compiled[source] = nil; error = nil
                    result = NSAppleScript(source: source)?.executeAndReturnError(&error)
                }
                if let error { c.resume(returning: (nil, (error[NSAppleScript.errorNumber] as? Int) ?? -1)) }
                else { c.resume(returning: (result, result == nil ? -1 : nil)) }
            }
        }
    }

    /// Is Spotify really playing? (Asked a moment after a start: "play track" can come back fine while nothing plays.)
    private static func isPlaying() async -> Bool {
        let r = await run("if \(app) is running then\ntell \(app) to return (player state is playing)\nelse\nreturn false\nend if")
        return r.result?.booleanValue == true
    }
    #endif

    /// Starts the playlist — or, with `playOn`, lets Spotify play on where it stopped. `gate` is asked right
    /// before Spotify is touched: the list may have been paused or ended while this waited.
    @MainActor static func play(_ uri: String, playOn: Bool, for runID: UUID, gate: @MainActor () -> Gate) async -> Outcome {
        // The address is data, never code: only "spotify:playlist:" and 22 letters and digits get through.
        guard SpotifyLink.isPlaylistURI(uri), !Prefs.quiet else { return .failed }
        guard installed else { return .notInstalled }
        #if os(iOS)
        // Spotify must not be asked while the app's own voice still sounds (the shout at the start): wait until
        // the sound is let go — at most 15 seconds — and a short moment more so Spotify sees it is free.
        for _ in 0..<60 where SoundDesk.shared.voice || Shout.shared.isBusy {
            try? await Task.sleep(nanoseconds: 250_000_000)
        }
        try? await Task.sleep(nanoseconds: 300_000_000)
        switch gate() { case .gone: return .gone; case .paused: return .paused; case .superseded: return .superseded; case .go: break }
        // The link to Spotify dies while Spotify is paused or asleep, so a start always goes through Spotify
        // itself: it opens for a moment, plays, and sends the owner straight back. Only with the app in front.
        guard UIApplication.shared.applicationState == .active else { return .failed }
        return await SpotifyRemote.shared.openAndPlay(playOn ? "" : uri, for: runID) ? .playing : .failed
        #else
        switch gate() { case .gone: return .gone; case .paused: return .paused; case .superseded: return .superseded; case .go: break }
        let script = playOn ? "tell \(app) to play" : "tell \(app) to play track \"\(uri)\""
        // Twice at most: Spotify may just have been opened by the asking and not be ready, and "play track" can
        // come back fine while nothing plays. After each asking a short wait, then a look whether it really plays.
        for wait: UInt64 in [1_500_000_000, 3_000_000_000] {
            if await run(script).error == notPermitted { return .notAllowed }
            try? await Task.sleep(nanoseconds: wait)
            // Spotify has been asked by now. The list ended or was paused in that moment: Spotify is paused
            // again, right here, so it never plays on after the list.
            switch gate() {
            case .go: break
            case .superseded: return .superseded
            case .gone: _ = await run("if \(app) is running then tell \(app) to pause"); return .gone
            case .paused: _ = await run("if \(app) is running then tell \(app) to pause"); return .startedThenPaused
            }
            if await isPlaying() {
                // One more look: the list may have ended or been paused during that question.
                switch gate() {
                case .go, .superseded: return .playing
                case .gone: _ = await run("if \(app) is running then tell \(app) to pause"); return .gone
                case .paused: _ = await run("if \(app) is running then tell \(app) to pause"); return .startedThenPaused
                }
            }
        }
        return .failed
        #endif
    }

    /// `runID`: the run this is done for, so a line about it never lands on another run's screen.
    #if os(macOS)
    /// The song Spotify plays now, or nil when it is not running or not playing.
    static func nowPlaying() async -> (track: String, artist: String)? {
        let r = await run("if \(app) is running then\ntell \(app)\nif player state is playing then return (name of current track) & linefeed & (artist of current track)\nend tell\nend if\nreturn \"\"")
        guard let text = r.result?.stringValue, !text.isEmpty else { return nil }
        let parts = text.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false)
        return (String(parts[0]), parts.count > 1 ? String(parts[1]) : "")
    }
    #endif

    @MainActor static func pause(for runID: UUID?) {
        #if os(iOS)
        SpotifyRemote.shared.send(.pause, for: runID)
        #else
        Task { @MainActor in
            let r = await run("if \(app) is running then tell \(app) to pause")
            if r.error == notPermitted { Music.shared.tell(notAllowed, canRetry: false, for: runID) }
            else if r.error != nil, await isPlaying() { Music.shared.tell(notPaused, canRetry: false, for: runID) }
        }
        #endif
    }

    /// 0.10: the next song of what plays. Spotify is never opened for it.
    @MainActor static func next(for runID: UUID) {
        #if os(iOS)
        SpotifyRemote.shared.next(for: runID)
        #else
        Task { @MainActor in
            let r = await run("if \(app) is running then\ntell \(app) to next track\nreturn true\nend if\nreturn false")
            if r.error == notPermitted { Music.shared.nextAnswered(ok: false, why: notAllowed, for: runID) }
            else {
                let ok = r.error == nil && r.result?.booleanValue == true
                Music.shared.nextAnswered(ok: ok, for: runID)
                guard ok else { return }
                // Looked at twice (1.2 s and 4 s after the skip): a Spotify that is only slow to load is not "ended".
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                guard !(await isPlaying()) else { return }
                try? await Task.sleep(nanoseconds: 2_800_000_000)
                if !(await isPlaying()) { Music.shared.playlistEnded(for: runID) }   // the last song was skipped
            }
        }
        #endif
    }

    @MainActor static func resume(for runID: UUID) {
        #if os(iOS)
        SpotifyRemote.shared.send(.resume, for: runID)
        #else
        Task { @MainActor in
            let r = await run("tell \(app) to play")
            if r.error == notPermitted { Music.shared.tell(notAllowed, canRetry: false, for: runID); return }
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            // (Paused again or over meanwhile: then it is right that nothing plays.)
            if let now = AppHandles.runs?.run, now.id == runID, !now.isPaused, !Music.shared.isOff, !(await isPlaying()) { Music.shared.tell("Spotify did not play on.", canRetry: true, for: runID) }
        }
        #endif
    }
}

/// The playlist's name, from Spotify's public page about it (no sign-in needed). Nil when offline or unknown.
enum SpotifyName {
    /// Pictures and tests: an invented name; Spotify is never asked.
    static let invented = "Deep focus"

    static func of(_ uri: String) async -> String? {
        if Prefs.quiet { return invented }
        guard let page = SpotifyLink.webURL(of: uri),
              var parts = URLComponents(string: "https://open.spotify.com/oembed") else { return nil }
        parts.queryItems = [URLQueryItem(name: "url", value: page.absoluteString)]
        guard let url = parts.url else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        guard let (data, reply) = try? await URLSession.shared.data(for: request),
              (reply as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let title = json["title"] as? String else { return nil }
        let name = ListDraft.tidy(title)   // one line, at most 60 letters
        return name.isEmpty ? nil : name
    }

    /// A short share link (https://spotify.link/…): follow it and find the playlist it leads to. Nil when it
    /// leads to no playlist or there is no internet.
    enum Followed: Equatable { case playlist(String), notAPlaylist, failed }
    static func resolve(_ short: URL) async -> Followed {
        if Prefs.quiet { return .failed }
        let request = URLRequest(url: short, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        guard let (data, reply) = try? await URLSession.shared.data(for: request) else { return .failed }
        if let landed = reply.url {
            if let uri = SpotifyLink.playlistURI(from: landed.absoluteString) { return .playlist(uri) }
            // It led to Spotify's own page of something else (a song, an album, an artist): that page names
            // other playlists too, so it is never searched.
            if landed.host?.lowercased() == "open.spotify.com" { return .notAPlaylist }
        }
        // Still on the short link's own small page: it carries the real link.
        if let uri = SpotifyLink.playlistURI(from: String(decoding: data.prefix(300_000), as: UTF8.self)) { return .playlist(uri) }
        return .failed
    }
}

/// The "Music" row of the list page: the chosen playlist; a tap opens the picker.
struct PlaylistRow: View {
    @Binding var playlist: String
    @Binding var name: String
    @State private var picking = false

    var body: some View {
        Button { picking = true } label: {
            HStack(spacing: 8) {
                IconSquare(symbol: "music.note.list", fill: Paint.of(6).fill, ink: Paint.of(6).ink)
                Text("Music").font(.body.weight(.bold)).foregroundStyle(Look.text)
                Spacer()
                Text(playlist.isEmpty ? "None" : !name.isEmpty ? name : PlaylistNames.name(of: playlist) ?? "Spotify playlist")
                    .font(.subheadline.weight(.heavy)).foregroundStyle(Look.soft).lineLimit(1)
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Look.soft)
            }.contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier("listPlaylist")
        .sheet(isPresented: $picking) { PlaylistPicker(playlist: $playlist, name: $name) }
        .onAppear { if RunMode.showKey == "playlists" { picking = true } }   // pictures only
    }
}

/// Picks the Spotify playlist that starts with the list: paste Spotify's "Copy link", or None.
struct PlaylistPicker: View {
    @Binding var playlist: String
    @Binding var name: String
    @Environment(\.dismiss) private var dismiss
    @State private var chosen = ""
    @State private var chosenName = ""
    @State private var link = ""
    @State private var asking = false
    @State private var nameMissing = false
    /// A short share link is being followed / led nowhere.
    @State private var following = false
    @State private var shortFailed = false
    @State private var shortNotPlaylist = false

    private var tint: Color { Paint.of(6).fill }
    private var wrong: Bool {
        !link.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && SpotifyLink.playlistURI(from: link) == nil && SpotifyLink.shortLink(in: link) == nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("playlistCancel")
                Spacer()
                Text("MUSIC").font(Look.heavy(24)).foregroundStyle(Look.text)
                Spacer()
                // Done before Spotify answered with the name: the name is fetched later and saved with the list.
                Button("Done") { playlist = chosen; name = chosen.isEmpty ? "" : chosenName; dismiss() }
                    .fontWeight(.heavy).accessibilityIdentifier("playlistDone")
            }
            .buttonStyle(.plain).foregroundStyle(tint).font(.body.weight(.semibold))
            Text("A Spotify playlist starts when the list starts, pauses with it and stops at the end.")
                .font(.subheadline).foregroundStyle(Look.soft).fixedSize(horizontal: false, vertical: true)
            current
            VStack(alignment: .leading, spacing: 6) {
                Text(chosen.isEmpty ? "Add a playlist" : "Another playlist").beastHeading(tint)
                HStack(spacing: 6) {
                    TextField("Spotify playlist link", text: $link)
                        .textFieldStyle(.plain).font(.body).foregroundStyle(Look.text)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never).keyboardType(.URL).submitLabel(.done)
                        #endif
                        .padding(.horizontal, 8).frame(minHeight: 36)
                        .background(Look.field, in: RoundedRectangle(cornerRadius: 8))
                        .accessibilityIdentifier("playlistLink")
                    PasteButton(payloadType: String.self) { got in
                        if let text = got.first { DispatchQueue.main.async { link = text } }
                    }
                    .labelStyle(.titleAndIcon).tint(tint).accessibilityIdentifier("playlistPaste")
                }
                if wrong || shortNotPlaylist {
                    Text("That is not a Spotify playlist link").font(.subheadline.weight(.bold)).foregroundStyle(Look.text)
                        .accessibilityIdentifier("playlistWrong")
                } else if following {
                    Text("Following the short link…").font(.subheadline).foregroundStyle(Look.soft)
                } else if shortFailed {
                    Text("That short link could not be followed. Use Share › Copy link to playlist in Spotify.")
                        .font(.subheadline.weight(.bold)).foregroundStyle(Look.text).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("playlistShortFailed")
                }
                Text("In Spotify: open the playlist, ••• › Share › Copy link to playlist. Then Paste here.")
                    .font(.caption).foregroundStyle(Look.soft).fixedSize(horizontal: false, vertical: true)
            }.beastCard(pad: 8)
            if !MusicBox.installed {
                Label(MusicBox.notInstalled, systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Look.text)
                    .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("playlistProblem")
            }
            #if os(iOS)
            Text("When the list starts, Spotify opens for a moment, starts the playlist and brings you back.")
                .font(.caption).foregroundStyle(Look.soft).fixedSize(horizontal: false, vertical: true)
            #endif
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Look.page.ignoresSafeArea())
        #if os(macOS)
        .frame(width: 420, height: 380)
        #else
        .presentationDetents([.medium, .large])
        #endif
        .onAppear {
            chosen = playlist; chosenName = name
            // Pictures only: an invented playlist is shown as chosen.
            if RunMode.showKey == "playlists", chosen.isEmpty { chosen = "spotify:playlist:5A3B1E00inventedPic001"; chosenName = "Morning power" }
            else if !chosen.isEmpty, chosenName.isEmpty {
                if let known = PlaylistNames.name(of: chosen) { chosenName = known } else { fetchName(of: chosen) }
            }
        }
        .onChange(of: link) { _, text in take(text) }
    }

    /// The playlist as it stands: its name with Remove, or None.
    private var current: some View {
        HStack(spacing: 8) {
            IconSquare(symbol: "music.note.list", fill: tint, ink: Paint.of(6).ink)
            VStack(alignment: .leading, spacing: 0) {
                Text(chosen.isEmpty ? "None" : chosenName.isEmpty ? "Spotify playlist" : chosenName)
                    .font(.body.weight(.bold)).foregroundStyle(Look.text).lineLimit(2).accessibilityIdentifier("playlistName")
                if chosen.isEmpty {
                    Text("No music starts with this list.").font(.caption).foregroundStyle(Look.soft)
                } else if asking {
                    Text("Asking Spotify for its name…").font(.caption).foregroundStyle(Look.soft)
                } else if nameMissing {
                    Text("Its name could not be fetched (no internet?). It still plays.").font(.caption).foregroundStyle(Look.soft)
                }
            }
            Spacer(minLength: 4)
            if !chosen.isEmpty {
                Button { chosen = ""; chosenName = ""; nameMissing = false } label: { Label("Remove", systemImage: "trash.fill") }
                    .buttonStyle(SlabButton(Paint.of(4), size: 15, height: 30)).fixedSize()
                    .accessibilityIdentifier("playlistRemove")
            }
        }.beastCard(pad: 8)
    }

    /// A whole playlist link in the box: it becomes the choice, the box empties, and Spotify is asked for its name.
    private func take(_ text: String) {
        shortFailed = false; shortNotPlaylist = false
        guard let uri = SpotifyLink.playlistURI(from: text) else {
            // A short share link (spotify.link/…): follow it to the playlist.
            guard let short = SpotifyLink.shortLink(in: text), !following else { return }
            following = true
            Task { @MainActor in
                // A moment first, so a link still being typed is not followed letter by letter.
                try? await Task.sleep(nanoseconds: 700_000_000)
                guard SpotifyLink.shortLink(in: link) == short else { following = false; take(link); return }
                let found = await SpotifyName.resolve(short)
                following = false
                guard SpotifyLink.shortLink(in: link) == short else { take(link); return }
                switch found {
                case .playlist(let uri): link = uri
                case .notAPlaylist: shortNotPlaylist = true
                case .failed: shortFailed = true
                }
            }
            return
        }
        link = ""
        guard uri != chosen else { return }
        chosen = uri; chosenName = ""
        fetchName(of: uri)
    }

    private func fetchName(of uri: String) {
        asking = true; nameMissing = false
        Task { @MainActor in
            let found = await SpotifyName.of(uri)
            if let found { PlaylistNames.keep(found, for: uri) }   // also when Done was pressed meanwhile
            guard chosen == uri else { return }
            asking = false
            if let found { chosenName = found } else { nameMissing = true }
        }
    }
}
