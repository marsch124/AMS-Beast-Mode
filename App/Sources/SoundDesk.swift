import AVFoundation
import BeastCore
#if os(iOS)
import UIKit
#endif

/// 0.7: the ONE owner of the iPhone's sound setting (the audio session). The shout, the call-outs, the background
/// sound and the voice commands never touch it themselves: each tells the desk one fact, and the desk sets the
/// session to fit all three facts at once.
/// - nothing going on → the session goes inactive (other apps' sound comes back up), everyday quiet setting `.ambient`.
/// - only the voice or the tones → `.playback` / `.voicePrompt`, other apps' sound ducked; given back after (as in 0.6).
/// - background loop (no microphone) → `.playback`, mixed with other apps, so his own music keeps playing under it.
/// - microphone listening → `.playAndRecord`, mixed, Bluetooth music in full quality, loudspeaker when no headphones,
///   and the iPhone's OWN microphone (AirPods' microphone would drop his music to phone-call quality).
/// - while the app's voice or tones sound on top of a loop or the microphone: other apps ducked, the loop turned
///   down, the microphone deaf; afterwards the session goes inactive for a moment (the only way other apps' sound
///   comes back up) and straight back to mixing, loop at full volume, microphone back on.
/// On the Mac there is no session: the desk only turns the loop down and the microphone deaf while the voice sounds.
/// Never anything in a test run.
@MainActor
final class SoundDesk {
    static let shared = SoundDesk()

    /// A background loop (or the list page's 3-second preview) is playing.
    private(set) var loop = false
    /// The microphone is listening for voice commands.
    private(set) var mic = false
    /// The app's own voice or tones are sounding.
    private(set) var voice = false
    /// A phone call (or another app's alarm) has taken the sound.
    private(set) var interrupted = false

    #if os(iOS)
    private var active = false
    private var ducking = false
    private var observers: [NSObjectProtocol] = []
    #endif

    private init() {
        #if os(iOS)
        let c = NotificationCenter.default, s = AVAudioSession.sharedInstance()
        observers.append(c.addObserver(forName: AVAudioSession.interruptionNotification, object: s, queue: .main) { n in
            let raw = n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let began = raw.flatMap(AVAudioSession.InterruptionType.init) == .began
            // "Began" only because the app was suspended in the background is no real interruption: ignore it,
            // or the app would come back thinking a call still holds the sound.
            // (1 = `.appWasSuspended`, named by number: Apple marks the name old, yet older systems still send it.)
            let reason = n.userInfo?[AVAudioSessionInterruptionReasonKey] as? UInt
            if began, reason == 1 { return }
            MainActor.assumeIsolated { SoundDesk.shared.interruption(began: began) }
        })
        observers.append(c.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { SoundDesk.shared.wake() }
        })
        observers.append(c.addObserver(forName: AVAudioSession.routeChangeNotification, object: s, queue: .main) { _ in
            MainActor.assumeIsolated { SoundDesk.shared.routeChanged() }
        })
        observers.append(c.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: s, queue: .main) { _ in
            MainActor.assumeIsolated { SoundDesk.shared.servicesReset() }
        })
        #endif
    }

    // MARK: - The three facts

    func setLoop(_ on: Bool) {
        guard on != loop else { return }
        loop = on
        apply()
    }

    func setMic(_ on: Bool) {
        guard on != mic else { return }
        mic = on
        apply()
    }

    /// Set by `Shout` only: its voice or a tone starts (true) or everything it had to say is over (false).
    func setVoice(_ on: Bool) {
        guard on != voice else { return }
        voice = on
        if on {
            VoiceCommands.shared.voiceSounding(true)     // the app must not hear itself
            BackgroundSound.shared.duck(true)
            apply()
        } else {
            apply()
            BackgroundSound.shared.duck(false)
            VoiceCommands.shared.voiceSounding(false)    // a fresh start, after the session is settled
        }
    }

    /// The app came to the front, or a run starts: an interruption whose end never arrived is over now,
    /// and the session is set afresh for what is going on.
    func wake() {
        #if os(iOS)
        guard !Prefs.quiet else { return }
        if interrupted {
            // Re-review: a call may still be going on. Only when the session can be switched on is it really over.
            guard (try? AVAudioSession.sharedInstance().setActive(true)) != nil else { return }
            interruption(began: false)
        } else if loop || mic || voice {
            apply()   // nothing of the desk's own on: leave the session alone (Talk it in may hold it)
        }
        #endif
    }

    // MARK: - The session (iPhone)

    private func apply() {
        #if os(iOS)
        guard !Prefs.quiet, !interrupted else { return }
        guard loop || mic || voice else { release(); return }
        let s = AVAudioSession.sharedInstance()
        // Other apps only come back up from ducking when this session goes inactive: once the voice is over and
        // the loop or the microphone carries on, go inactive for a moment (loop held) and straight back.
        var held = false
        if ducking, !voice, active {
            BackgroundSound.shared.hold(true); held = true
            try? s.setActive(false, options: .notifyOthersOnDeactivation)
            active = false; ducking = false
        }
        do {
            if mic {
                let base: AVAudioSession.CategoryOptions = [.allowBluetoothA2DP, .defaultToSpeaker]
                try s.setCategory(.playAndRecord, mode: .default, options: base.union(voice ? .duckOthers : .mixWithOthers))
            } else if loop {
                try s.setCategory(.playback, mode: .default, options: voice ? [.duckOthers, .interruptSpokenAudioAndMixWithOthers] : [.mixWithOthers])
            } else {
                try s.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
            }
            try s.setActive(true)
            active = true; ducking = voice
            if mic { preferBuiltInMic() }
        } catch {
            // The players and the microphone report their own failure; nothing more the desk can do.
        }
        if held { BackgroundSound.shared.hold(false) }
        #endif
    }

    #if os(iOS)
    /// Gives the sound back: other apps' music comes up again, and the app returns to its quiet everyday setting.
    /// Tried once more a moment later if the system is still busy with another sound (as in 0.6.4).
    private func release(retry: Bool = true) {
        guard !loop, !mic, !voice, !interrupted else { return }
        let s = AVAudioSession.sharedInstance()
        do {
            try s.setActive(false, options: .notifyOthersOnDeactivation)
            active = false; ducking = false
            try? s.setCategory(.ambient)
        } catch {
            if retry {
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 400_000_000)
                    self.release(retry: false)
                }
            }
        }
    }

    /// The iPhone's own microphone, so AirPods stay in full-quality music (their microphone would make them a phone call).
    private func preferBuiltInMic() {
        let s = AVAudioSession.sharedInstance()
        guard s.currentRoute.inputs.first?.portType != .builtInMic,
              let own = s.availableInputs?.first(where: { $0.portType == .builtInMic }) else { return }
        try? s.setPreferredInput(own)
    }

    /// A phone call: everything stops cleanly. When it is over and a run is still on, the loop and the listening come back.
    private func interruption(began: Bool) {
        guard !Prefs.quiet else { return }
        if began {
            interrupted = true; active = false; ducking = false
            VoiceCommands.shared.interrupted()
            BackgroundSound.shared.interrupted()
            Shout.shared.stop()
        } else {
            interrupted = false
            if let run = AppHandles.runs?.run, !run.isPaused { BackgroundSound.shared.resume(run) }
            apply()
            VoiceCommands.shared.afterInterruption()
        }
    }

    /// Headphones in or out, AirPods connected: keep the iPhone's own microphone while listening. Never more than that.
    private func routeChanged() {
        guard !Prefs.quiet, !interrupted, mic, active else { return }
        preferBuiltInMic()
    }

    /// The system's sound service restarted (rare): every player and the microphone must be made new.
    private func servicesReset() {
        guard !Prefs.quiet else { return }
        active = false; ducking = false
        BackgroundSound.shared.servicesReset()
        VoiceCommands.shared.servicesReset()
        apply()
    }
    #endif
}
