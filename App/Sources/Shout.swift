import AVFoundation
import BeastCore

/// Reads one shout out loud when a task starts (0.6, the owner's wish).
/// Music or a podcast that is playing gets quieter for the moment and then comes back.
/// Settings has a switch to turn it off; never in test runs.
/// 0.7: the app's ONLY voice and tones — the call-outs (`say`) and the voice-command answer (`confirm`) speak through
/// it too, so one can never talk over another. It tells `SoundDesk` when it starts and when it is all over;
/// the desk sets the sound (Shout no longer touches the iPhone's sound setting itself).
@MainActor
final class Shout: NSObject, AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate {
    static let shared = Shout()
    static let settingKey = "shoutQuotes"
    static let happyKey = "happyTones"

    private let voice = AVSpeechSynthesizer()
    private var bag = QuoteBag()
    private var player: AVAudioPlayer?
    private let beepSound = Tones.wav(Tones.beep, volume: 0.35)
    private let happySound = Tones.wav(Tones.happy, volume: 0.45)
    private let confirmSound = Tones.wav(Tones.confirm, volume: 0.18)
    /// The line being spoken now, and whether the beep follows it.
    private var current: ObjectIdentifier?
    private var beepAfter = false

    static var wanted: Bool { UserDefaults.standard.object(forKey: settingKey) as? Bool ?? true }
    static var happyWanted: Bool { UserDefaults.standard.object(forKey: happyKey) as? Bool ?? true }
    private static var quiet: Bool { Prefs.quiet }

    /// The voice is talking or a tone is playing.
    var isBusy: Bool { current != nil || player != nil }

    override private init() {
        super.init()
        voice.delegate = self
    }

    /// "<task name>. <quote>", then the beep.
    func taskStarted(_ task: String) {
        guard Self.wanted, !Self.quiet else { return }
        // 0.7: the owner's own shouts (Settings › Voice › Your shouts); the seven the app came with until he changes them.
        bag.use(AppHandles.store?.data.settings.shouts ?? QuoteBag.quotes)
        speak(QuoteBag.spoken(task: task, quote: bag.next()), beep: true)
    }

    /// 0.7: one line in the same voice — no quote, no beep (the call-outs).
    func say(_ line: String) {
        guard !Self.quiet else { return }
        speak(line, beep: false)
    }

    /// 0.7: a very short soft low note: a voice command was heard. Never over the voice.
    func confirm() {
        guard !Self.quiet, !isBusy else { return }
        SoundDesk.shared.setVoice(true)
        play(confirmSound)
    }

    /// Stops a shout at once (the Beast Mode ended).
    func stop() {
        current = nil
        voice.stopSpeaking(at: .immediate)
        player?.stop(); player = nil
        over()
    }

    /// 0.6.4: happy rising tones when the whole list is done (Settings › Voice can turn them off).
    func listDone() {
        guard Self.happyWanted, !Self.quiet else { return }
        current = nil
        voice.stopSpeaking(at: .immediate)
        SoundDesk.shared.setVoice(true)
        play(happySound)
    }

    private func speak(_ line: String, beep: Bool) {
        // 0.7: Voice volume at "Off" — nothing is said; the beep (its own volume) still marks the start of a task.
        guard Prefs.voiceVolume > 0, !line.isEmpty else {
            voice.stopSpeaking(at: .immediate); current = nil
            if beep, Prefs.tonesVolume > 0 { SoundDesk.shared.setVoice(true); play(beepSound) } else { over() }
            return
        }
        SoundDesk.shared.setVoice(true)          // the sound is set before the first word
        player?.stop(); player = nil
        current = nil
        voice.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: line)
        u.voice = AVSpeechSynthesisVoice(language: "en-US")
        u.rate = AVSpeechUtteranceDefaultSpeechRate
        u.pitchMultiplier = 0.85
        u.volume = Prefs.voiceVolume
        let id = ObjectIdentifier(u)
        current = id
        beepAfter = beep
        voice.speak(u)
        // Safety: should the voice never report back, the loop and the microphone must not stay turned down.
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 20_000_000_000)
            if self.current == id { self.current = nil; self.over() }
        }
    }

    private func play(_ sound: Data) {
        player?.stop()
        guard Prefs.tonesVolume > 0, let p = try? AVAudioPlayer(data: sound) else { player = nil; over(); return }
        p.volume = Prefs.tonesVolume
        p.delegate = self
        player = p
        if !p.play() { player = nil; over() }
    }

    /// Everything the voice had to say is over: the desk may give the sound back.
    private func over() {
        if !isBusy { SoundDesk.shared.setVoice(false) }
    }

    /// 0.6.4: a short beep once the voice is done, so you know it has finished talking.
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        let id = ObjectIdentifier(u)
        Task { @MainActor in
            guard self.current == id else { return }    // an older line that was cut off
            self.current = nil
            if self.beepAfter { self.play(self.beepSound) } else { self.over() }
        }
    }
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) {
        let id = ObjectIdentifier(u)
        Task { @MainActor in
            guard self.current == id else { return }
            self.current = nil
            self.over()
        }
    }
    nonisolated func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully flag: Bool) {
        let id = ObjectIdentifier(p)
        Task { @MainActor in
            if let mine = self.player, ObjectIdentifier(mine) == id { self.player = nil }
            self.over()
        }
    }
}
