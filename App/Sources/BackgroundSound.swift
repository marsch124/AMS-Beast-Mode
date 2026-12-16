import AVFoundation
import BeastCore

/// 0.7 (pick 4): the list's background sound while it runs — rain, drums, a ticking clock or a heartbeat,
/// made in the app (`BackSounds`), looping quietly under everything. Paused with the run, gone when it ends.
/// It goes through `SoundDesk`: on the iPhone his own music keeps playing under it.
/// Also plays a 3-second taste in the list page when a sound is picked. Never in test runs.
@MainActor
final class BackgroundSound: RunListener {
    static let shared = BackgroundSound()
    private init() {}

    private var made: [BackSound: Data] = [:]
    /// The run's loop, and which run it belongs to.
    private var player: AVAudioPlayer?
    private var sound: BackSound = .none
    private var runID: UUID?
    /// The run is on and not paused.
    private var shouldPlay = false
    /// The desk asked to hold the sound for a moment (while the session is reset).
    private var held = false
    private var ducked = false
    private var preview: AVAudioPlayer?
    /// The run whose loop was stopped after 10 minutes paused: Resume starts it again.
    private var longPaused: UUID?
    private var previewEnd: Task<Void, Never>?

    /// A run's loop is meant to be sounding now.
    var isLoopOn: Bool { player != nil && shouldPlay }

    private static func volume(_ s: BackSound) -> Float { (s == .rain ? 0.3 : 0.22) * Prefs.soundVolume }   // × the owner's slider (Settings › Volume)
    /// While the voice speaks the loop goes down to this share of its volume.
    private static let duckShare: Float = 0.3

    // MARK: - The run

    func runStarted(_ run: ActiveRun) { start(run) }

    func runChanged(_ run: ActiveRun) {
        if player == nil, run.id == longPaused, !run.isPaused { start(run); return }   // resumed after a long pause
        guard player != nil, run.id == runID else { return }
        shouldPlay = !run.isPaused
        refresh()
    }

    func runEnded(_ record: RunRecord, completed: Bool) { stopLoop(); longPaused = nil }

    /// Paused more than 10 minutes (the voice commands' 30-second check): the loop stops altogether; Resume starts it again.
    func longPause(_ run: ActiveRun) {
        guard player != nil, run.id == runID, run.isPaused else { return }
        stopLoop()
        longPaused = run.id
    }

    /// The run screen is (back) on: a run restored after the app was closed, or one that came back after a call,
    /// starts its loop again. Does nothing when it is already playing.
    func resume(_ run: ActiveRun) {
        guard !Prefs.quiet, !SoundDesk.shared.interrupted else { return }
        if player == nil, run.id == longPaused, run.isPaused { return }   // stays off until Resume
        if player == nil || run.id != runID { start(run) } else { shouldPlay = !run.isPaused; refresh() }
    }

    private func start(_ run: ActiveRun) {
        stopLoop()
        longPaused = nil
        guard !Prefs.quiet else { return }
        let s = BackSound.of(run.sound)
        guard s != .none else { return }
        stopPreview()
        guard let data = data(s), let p = try? AVAudioPlayer(data: data) else {
            AppHandles.store?.say("The background sound could not start.")
            return
        }
        p.numberOfLoops = -1
        p.volume = Self.volume(s) * (ducked ? Self.duckShare : 1)
        p.prepareToPlay()
        player = p; sound = s; runID = run.id
        shouldPlay = !run.isPaused
        refresh()
    }

    private func stopLoop() {
        player?.stop(); player = nil
        runID = nil; sound = .none; shouldPlay = false
        tellDesk()
    }

    /// Plays or pauses to match the run; the desk sets the sound first and gives it back after.
    private func refresh() {
        guard let p = player else { tellDesk(); return }
        let want = shouldPlay && !SoundDesk.shared.interrupted
        if want {
            tellDesk()
            if !held, !p.isPlaying, !p.play() { AppHandles.store?.say("The background sound could not start.") }
        } else {
            if p.isPlaying { p.pause() }
            tellDesk()
        }
    }

    private func tellDesk() {
        SoundDesk.shared.setLoop((isLoopOn && !SoundDesk.shared.interrupted) || preview != nil)
    }

    private func data(_ s: BackSound) -> Data? {
        if let d = made[s] { return d }
        let d = BackSounds.wav(s)
        made[s] = d
        return d
    }

    // MARK: - Told by the desk

    /// Turned down while the app's voice speaks, back up after.
    func duck(_ on: Bool) {
        ducked = on
        let share: Float = on ? Self.duckShare : 1
        player?.setVolume(Self.volume(sound) * share, fadeDuration: 0.25)
    }

    /// Held for a moment while the desk resets the session, then played on from where it was.
    func hold(_ on: Bool) {
        held = on
        if on {
            if player?.isPlaying == true { player?.stop() }   // stop() keeps the place; it frees the sound for the reset
        } else if let p = player, shouldPlay, !SoundDesk.shared.interrupted, !p.isPlaying {
            p.play()
        }
    }

    /// A phone call took the sound (the system has paused the loop already).
    func interrupted() {
        player?.pause()
        stopPreview()
        tellDesk()
    }

    /// The system's sound service restarted: the old player is dead, make a new one.
    func servicesReset() {
        player = nil; runID = nil
        stopPreview()
        if let run = AppHandles.runs?.run { start(run) } else { tellDesk() }
    }

    // MARK: - The list page's taste

    /// 3 seconds of the sound just picked, fading out at the end.
    func preview(_ s: BackSound) {
        stopPreview()
        guard !Prefs.quiet, s != .none, !isLoopOn else { return }
        guard let data = data(s), let p = try? AVAudioPlayer(data: data) else { return }
        p.volume = Self.volume(s)
        preview = p
        tellDesk()
        guard p.play() else { stopPreview(); return }
        previewEnd = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            guard !Task.isCancelled else { return }
            p.setVolume(0, fadeDuration: 0.5)
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !Task.isCancelled, self?.preview === p else { return }
            self?.stopPreview()
        }
    }

    func stopPreview() {
        previewEnd?.cancel(); previewEnd = nil
        guard let p = preview else { return }
        p.stop(); preview = nil
        tellDesk()
    }
}
