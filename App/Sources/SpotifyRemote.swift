#if os(iOS)
import AVFoundation
import Foundation
import Security
import SpotifyiOS
import UIKit

/// 0.8: the iPhone's link to the Spotify app, through Spotify's own iOS kit (App Remote). The recipe is AMS Workout
/// Companion's (3.7 to 3.7.2), with its lessons:
///  • the link dies while Spotify is paused or asleep, so STARTING music always goes through Spotify itself
///    (`openAndPlay`: Spotify opens for a moment, plays, and sends the owner straight back);
///  • Spotify refuses while the app still holds the sound, so `MusicBox.play` waits for the voice first;
///  • the kit lets go while the app is away and links again on return.
/// Pause and Resume go through the link when it is up, and the link is made on demand with the saved key.
/// Only the app's public id is in here — never a secret.
@MainActor
final class SpotifyRemote: NSObject {
    static let shared = SpotifyRemote()

    /// The app's public id at Spotify (not a secret).
    private static let clientID = "5f40f22788214d84a2c733054f588bb7"
    private static let redirect = URL(string: "amsbeastmode://spotify-callback")!

    enum Command { case pause, resume }

    private var connected = false
    /// A link is being made; `attempt` tells one try from the next, so a try that never answers can be given up.
    private var connecting = false
    private var attempt = 0
    /// What to do as soon as the link is up, and the run it is for (so a line about it finds the right run).
    private var waiting: (command: Command, run: UUID?, n: Int)?
    private var parked = 0
    /// Spotify is telling its song changes (false: it refused, so no song line is shown).
    private var watching = false
    /// The run Spotify was last opened for — also kept on the device, because Spotify's answer can arrive in a
    /// freshly started app (the iPhone may close the app while Spotify is in front).
    private static let openedForKey = "musicOpenedForRun"
    private var openedFor: UUID? {
        get { UserDefaults.standard.string(forKey: Self.openedForKey).flatMap { UUID(uuidString: $0) } }
        set { UserDefaults.standard.set(newValue?.uuidString, forKey: Self.openedForKey) }
    }
    /// When Spotify was last opened to play: for a few seconds its answer is on the way, so no second link is tried.
    private var openedAt = Date.distantPast

    private lazy var remote: SPTAppRemote = {
        let r = SPTAppRemote(configuration: SPTConfiguration(clientID: Self.clientID, redirectURL: Self.redirect), logLevel: .none)
        r.delegate = self
        return r
    }()

    /// True when the Spotify app is on this iPhone.
    var installed: Bool {
        guard let url = URL(string: "spotify:") else { return false }
        return UIApplication.shared.canOpenURL(url)
    }

    // MARK: Starting (through Spotify itself)

    /// Spotify opens, plays `uri` ("" = plays on where it stopped) and comes back. False when Spotify did not
    /// open — or gave no sign within 8 seconds (so nothing ever waits for it for good).
    /// A yes that comes later than that (Spotify's answer) still counts: `Music.spotifyAnswered` takes it.
    func openAndPlay(_ uri: String, for run: UUID) async -> Bool {
        waiting = nil
        openedAt = Date()
        openedFor = run
        return await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            var answered = false
            let answer: @MainActor (Bool) -> Void = { ok in
                guard !answered else { return }
                answered = true
                if !ok { self.openedAt = .distantPast }
                c.resume(returning: ok)
            }
            remote.authorizeAndPlayURI(uri) { ok in Task { @MainActor in answer(ok) } }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 8_000_000_000)
                answer(false)
            }
        }
    }

    /// amsbeastmode://spotify-callback — Spotify's answer. True when the address was Spotify's.
    func handle(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "amsbeastmode", url.host == "spotify-callback" else { return false }
        openedAt = .distantPast
        let run = openedFor
        openedFor = nil
        let answer = remote.authorizationParameters(from: url)
        if let token = answer?[SPTAppRemoteAccessTokenKey] {
            Token.save(token)
            Music.shared.spotifyAnswered(true, for: run)   // it plays: only now does this run's music count as started
            connect(with: token)
        } else {
            waiting = nil
            let why = answer?[SPTAppRemoteErrorDescriptionKey].map { "Spotify said: \($0)" } ?? "Spotify did not allow Beast Mode to play music."
            Music.shared.spotifyAnswered(false, why: why, for: run)   // it never started: Play music asks for the playlist again
        }
        return true
    }

    // MARK: The link

    private func connect(with token: String) {
        guard !connecting else { remote.connectionParameters.accessToken = token; return }
        if remote.isConnected { connected = true; flush(); return }
        connecting = true
        attempt += 1
        let mine = attempt
        remote.connectionParameters.accessToken = token
        remote.connect()
        // A try that never answers (the app went away in the middle of it) is given up after 8 seconds, so
        // nothing stays parked behind it.
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            guard self.connecting, self.attempt == mine else { return }
            self.connecting = false
            if self.remote.isConnected { self.connected = true; self.flush() } else { self.asleep() }
        }
    }

    /// Back in front while a list's music is on: link again with the saved key (Spotify must be running).
    func reconnectIfUseful() {
        guard !connected, !connecting, Date().timeIntervalSince(openedAt) > 10, let token = Token.load() else { return }
        connect(with: token)
    }

    /// Leaving the app: Spotify's kit asks to let go, and to link again on return.
    /// Not while a Pause or Resume is still on its way out: that one goes first.
    func disconnect() {
        guard waiting == nil, !connecting else { return }
        guard remote.isConnected else { return }
        remote.disconnect()
        connected = false
        Music.shared.spotifyPlays(track: nil, artist: nil, paused: true, context: nil)   // no link, no line
    }

    // MARK: Pause and play on

    func send(_ command: Command, for run: UUID?) { send(command, for: run, tries: 2) }

    private func send(_ command: Command, for run: UUID?, tries: Int) {
        guard remote.isConnected, let player = remote.playerAPI else {
            connected = false
            parked += 1
            let mine = parked
            waiting = (command, run, mine)
            if connecting { return }   // that try has its own 8-second limit, and sends or gives up then
            // Spotify was opened a moment ago: its answer makes the link, and the command goes out then. If no
            // answer comes within 10 seconds, the link is tried with the saved key — or the line is shown.
            if Date().timeIntervalSince(openedAt) < 10 {
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 10_000_000_000)
                    guard self.waiting?.n == mine, !self.connecting else { return }
                    if self.remote.isConnected { self.connected = true; self.flush() }
                    else if let token = Token.load() { self.connect(with: token) } else { self.asleep() }
                }
                return
            }
            if let token = Token.load() { connect(with: token) } else { asleep() }
            return
        }
        let answer: SPTAppRemoteCallback = { [weak self] _, error in
            Task { @MainActor in
                guard let self else { return }
                guard error != nil else {
                    // Resume went through: ask afresh what plays, so the song line is back at once.
                    if command == .resume { try? await Task.sleep(nanoseconds: 700_000_000); self.refreshPlayer() }
                    return
                }
                // The link was dead after all (the iPhone put one of the two apps to sleep): make it anew, once.
                if self.remote.isConnected { self.remote.disconnect() }
                self.connected = false
                if tries > 1 {
                    try? await Task.sleep(nanoseconds: 600_000_000)
                    self.send(command, for: run, tries: tries - 1)
                } else {
                    self.parked += 1
                    self.waiting = (command, run, self.parked)
                    self.asleep()
                }
            }
        }
        switch command {
        case .pause: player.pause(answer)
        case .resume: player.resume(answer)
        }
    }

    /// The link is up: what was waiting goes out.
    private func flush() {
        guard let w = waiting else { return }
        waiting = nil
        send(w.command, for: w.run, tries: 1)
    }

    /// No link could be made: Spotify is paused, asleep or closed — or the saved key is over (about an hour).
    private func asleep() {
        guard let w = waiting else { return }
        waiting = nil
        let run = w.run
        switch w.command {
        case .resume:
            // Wake Spotify the way a start does (it plays on where it stopped) — only with the app in front.
            guard UIApplication.shared.applicationState == .active else {
                Music.shared.tell("The music is paused in Spotify.", canRetry: true, for: run); return
            }
            guard let run else { return }
            Task { @MainActor in
                if !(await self.openAndPlay("", for: run)) { Music.shared.tell("Spotify did not play on.", canRetry: true, for: run) }
            }
        case .pause:
            // Spotify could not be reached (the screen was dark, or the key is over). A sleeping Spotify plays
            // nothing, and then there is nothing to say — but when another app's sound is still playing, the
            // music goes on: say so (on the run screen, or on the front page once the list is over).
            if AVAudioSession.sharedInstance().isOtherAudioPlaying { Music.shared.tell(MusicBox.notPaused, canRetry: false, for: run) }
        }
    }

    /// The saved key with the time Spotify handed it over (its answer arrives seconds after it made the key).
    /// Spotify's keys last an hour; to be on the safe side it counts as gone after 50 minutes.
    enum Token {
        private static let service = "ams.beastmode.spotify"
        private static let life: TimeInterval = 50 * 60

        private static var match: [String: Any] {
            [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
             kSecAttrAccount as String: "token"]
        }

        static func save(_ token: String) {
            let data = Data("\(Date().timeIntervalSince1970)|\(token)".utf8)
            SecItemDelete(match as CFDictionary)
            var add = match
            add[kSecValueData as String] = data
            add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            SecItemAdd(add as CFDictionary, nil)
        }

        static func load() -> String? {
            var q = match
            q[kSecReturnData as String] = true
            var out: CFTypeRef?
            guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data,
                  let text = String(data: data, encoding: .utf8), let bar = text.firstIndex(of: "|"),
                  let when = TimeInterval(text[..<bar]) else { return nil }
            guard Date().timeIntervalSince1970 - when < life else { return nil }
            return String(text[text.index(after: bar)...])
        }
    }
}

extension SpotifyRemote: SPTAppRemoteDelegate {
    nonisolated func appRemoteDidEstablishConnection(_ appRemote: SPTAppRemote) {
        Task { @MainActor in
            connected = true; connecting = false
            flush()
            watchPlayer()
        }
    }

    nonisolated func appRemote(_ appRemote: SPTAppRemote, didFailConnectionAttemptWithError error: Error?) {
        Task { @MainActor in
            connected = false; connecting = false
            Music.shared.spotifyPlays(track: nil, artist: nil, paused: true, context: nil)
            asleep()
        }
    }

    nonisolated func appRemote(_ appRemote: SPTAppRemote, didDisconnectWithError error: Error?) {
        Task { @MainActor in
            connected = false; connecting = false
            Music.shared.spotifyPlays(track: nil, artist: nil, paused: true, context: nil)   // no link, no line
        }
    }
}

/// 0.9: "Now playing". While the link is up, Spotify tells every change of song; Spotify is never opened for this.
extension SpotifyRemote: SPTAppRemotePlayerStateDelegate {
    /// The link is up: ask for the song now, and for every change from here on.
    fileprivate func watchPlayer() {
        guard let player = remote.playerAPI else { return }
        player.delegate = self
        subscribe(tries: 2)
        refreshPlayer()
    }

    /// Asks Spotify to tell every change of song. Refused: once more after a second. Refused again: no line at
    /// all (a song that would never change again is worse than none) until the link is made anew.
    private func subscribe(tries: Int) {
        guard let player = remote.playerAPI, remote.isConnected else { return }
        watching = true
        player.subscribe(toPlayerState: { [weak self] _, error in
            guard error != nil else { return }
            Task { @MainActor in
                guard let self else { return }
                if tries > 1 {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    self.subscribe(tries: tries - 1)
                } else {
                    self.watching = false
                    Music.shared.spotifyPlays(track: nil, artist: nil, paused: true, context: nil)
                }
            }
        })
    }

    /// 0.10: Next song. Only over a link that is up (the song line shows only then); no link is made for it.
    func next(for run: UUID) {
        guard remote.isConnected, let player = remote.playerAPI else { Music.shared.nextAnswered(ok: false, for: run); return }
        player.skip(toNext: { [weak self] _, error in
            Task { @MainActor in
                guard let self else { return }
                guard error == nil else {
                    // The link was dead after all, as in `send`: drop it, so no stale song stays on screen.
                    if self.remote.isConnected { self.remote.disconnect() }
                    self.connected = false
                    Music.shared.spotifyPlays(track: nil, artist: nil, paused: true, context: nil)
                    Music.shared.nextAnswered(ok: false, for: run)
                    return
                }
                Music.shared.nextAnswered(ok: true, for: run)
                // Spotify tells the new song by itself. Asked once more — and if nothing plays now, the playlist is over.
                // Looked at twice (1.2 s and 4 s after the skip): a Spotify that is only slow to load is not "ended".
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                guard await self.nothingPlays() else { return }
                try? await Task.sleep(nanoseconds: 2_800_000_000)
                if await self.nothingPlays() { Music.shared.playlistEnded(for: run) }
            }
        })
    }

    /// Asks Spotify now: true only when it answers that it is paused. (No link or no answer: not known, so false.)
    private func nothingPlays() async -> Bool {
        guard remote.isConnected, let player = remote.playerAPI else { return false }
        return await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            player.getPlayerState { [weak self] state, _ in
                guard let state = state as? SPTAppRemotePlayerState else { c.resume(returning: false); return }
                let facts = Self.facts(state)
                c.resume(returning: facts.paused)
                Task { @MainActor in self?.tell(facts) }
            }
        }
    }

    /// Asks once what plays now (when the link comes up, and after a Resume went through).
    func refreshPlayer() {
        guard remote.isConnected, let player = remote.playerAPI else { return }
        player.getPlayerState { [weak self] state, _ in
            guard let state = state as? SPTAppRemotePlayerState else { return }
            let facts = Self.facts(state)
            Task { @MainActor in self?.tell(facts) }
        }
    }

    /// Read with care: Spotify's kit says none of these can be missing, yet the playlist (and a song between
    /// two songs) can be — and reading a missing one the plain way would crash.
    nonisolated private static func facts(_ s: SPTAppRemotePlayerState) -> (track: String, artist: String, paused: Bool, context: String) {
        let o = s as AnyObject
        let track = (o.value(forKeyPath: "track.name") as? String) ?? ""
        let artist = (o.value(forKeyPath: "track.artist.name") as? String) ?? ""
        let context = ((o.value(forKey: "contextURI") as? NSURL)?.absoluteString) ?? ""
        return (track, artist, s.isPaused, context)
    }

    private func tell(_ f: (track: String, artist: String, paused: Bool, context: String)) {
        guard watching else { return }   // without the changes coming in, a song would go stale: no line
        Music.shared.spotifyPlays(track: f.track, artist: f.artist, paused: f.paused, context: f.context.isEmpty ? nil : f.context)
    }

    nonisolated func playerStateDidChange(_ playerState: SPTAppRemotePlayerState) {
        let facts = Self.facts(playerState)
        Task { @MainActor in self.tell(facts) }
    }
}
#endif
