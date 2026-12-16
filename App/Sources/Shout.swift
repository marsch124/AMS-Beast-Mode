import AVFoundation
import BeastCore

/// Reads one shout out loud when a task starts (0.6, the owner's wish).
/// Music or a podcast that is playing gets quieter for the moment and then comes back.
/// Settings has a switch to turn it off; never in test runs.
@MainActor
final class Shout: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = Shout()
    static let settingKey = "shoutQuotes"

    private let voice = AVSpeechSynthesizer()
    private var bag = QuoteBag()

    static var wanted: Bool { UserDefaults.standard.object(forKey: settingKey) as? Bool ?? true }

    override private init() {
        super.init()
        voice.delegate = self
    }

    func taskStarted(_ task: String) {
        guard Self.wanted, !ProcessInfo.processInfo.arguments.contains("-uiTesting") else { return }
        let line = QuoteBag.spoken(task: task, quote: bag.next())
        #if os(iOS)
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .voicePrompt, options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
        try? s.setActive(true)
        #endif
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
        release()
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        Task { @MainActor in self.release() }
    }
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) {
        Task { @MainActor in self.release() }
    }

    /// Gives the sound back: other apps' music comes up again, and the app returns to its quiet everyday setting.
    /// Tried once more a moment later if the system is still busy with another sound.
    private func release(retry: Bool = true) {
        #if os(iOS)
        guard !voice.isSpeaking else { return }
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
