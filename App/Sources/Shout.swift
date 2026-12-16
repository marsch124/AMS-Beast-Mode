import AVFoundation
import BeastCore

/// Reads one shout out loud when a task starts (0.6, the owner's wish).
/// Music or a podcast that is playing gets quieter for the moment and then comes back.
/// Settings has a switch to turn it off; never in test runs.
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

    static var wanted: Bool { UserDefaults.standard.object(forKey: settingKey) as? Bool ?? true }
    static var happyWanted: Bool { UserDefaults.standard.object(forKey: happyKey) as? Bool ?? true }
    private static var quiet: Bool { ProcessInfo.processInfo.arguments.contains("-uiTesting") }

    override private init() {
        super.init()
        voice.delegate = self
    }

    func taskStarted(_ task: String) {
        guard Self.wanted, !Self.quiet else { return }
        let line = QuoteBag.spoken(task: task, quote: bag.next())
        takeSound()
        player?.stop(); player = nil
        voice.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: line)
        u.voice = AVSpeechSynthesisVoice(language: "en-US")
        u.rate = AVSpeechUtteranceDefaultSpeechRate
        u.pitchMultiplier = 0.85
        u.volume = 1
        voice.speak(u)
    }

    /// Stops a shout at once (the Beast Mode ended).
    func stop() {
        voice.stopSpeaking(at: .immediate)
        player?.stop(); player = nil
        release()
    }

    /// 0.6.4: happy rising tones when the whole list is done (Settings › Voice can turn them off).
    func listDone() {
        guard Self.happyWanted, !Self.quiet else { return }
        voice.stopSpeaking(at: .immediate)
        takeSound()
        play(happySound)
    }

    private func takeSound() {
        #if os(iOS)
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
        try? s.setActive(true)
        #endif
    }

    private func play(_ sound: Data) {
        player?.stop()
        guard let p = try? AVAudioPlayer(data: sound) else { release(); return }
        p.delegate = self
        player = p
        if !p.play() { player = nil; release() }
    }

    /// 0.6.4: a short beep once the voice is done, so you know it has finished talking.
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        Task { @MainActor in self.play(self.beepSound) }
    }
    nonisolated func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            if self.player === p { self.player = nil }
            self.release()
        }
    }
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) {
        Task { @MainActor in self.release() }
    }

    /// Gives the sound back: other apps' music comes up again, and the app returns to its quiet everyday setting.
    /// Tried once more a moment later if the system is still busy with another sound.
    private func release(retry: Bool = true) {
        #if os(iOS)
        guard !voice.isSpeaking, player == nil else { return }
        let s = AVAudioSession.sharedInstance()
        do {
            try s.setActive(false, options: .notifyOthersOnDeactivation)
            try? s.setCategory(.ambient)
        } catch {
            if retry {
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 400_000_000)
                    self.release(retry: false)
                }
            }
        }
        #endif
    }
}
