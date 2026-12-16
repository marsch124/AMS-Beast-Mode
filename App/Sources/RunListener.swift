import Foundation
import BeastCore

/// 0.7: the parts that follow a running Beast Mode without sitting in RunCenter: the background sound, the
/// call-outs, the voice commands, the music, the beast that pops up. RunCenter tells each of them what happened.
@MainActor
protocol RunListener: AnyObject {
    /// A list was started (its first task is on).
    func runStarted(_ run: ActiveRun)
    /// The next task is on (not called for the first one).
    func stepStarted(_ run: ActiveRun, after outcome: TaskResult.Outcome)
    /// Paused or resumed, or a minute was added: `run` is how it stands now.
    func runChanged(_ run: ActiveRun)
    /// It is over. `completed` = the last task was ticked Done or Skipped; false = ended with End.
    func runEnded(_ record: RunRecord, completed: Bool)
}

extension RunListener {
    func runStarted(_ run: ActiveRun) {}
    func stepStarted(_ run: ActiveRun, after outcome: TaskResult.Outcome) {}
    func runChanged(_ run: ActiveRun) {}
    func runEnded(_ record: RunRecord, completed: Bool) {}
}

@MainActor
enum RunListeners {
    /// Every listener, in the order they hear things. Each lives in its own file.
    static let all: [RunListener] = [BackgroundSound.shared, CallOuts.shared, VoiceCommands.shared, Music.shared, BeastPeek.shared]
}

/// The switches of 0.7, kept on this device (Settings).
enum Prefs {
    static let callOutsKey = "callOuts"
    static let voiceCommandsKey = "voiceCommands"
    static let beastPopsKey = "beastPops"
    private static func on(_ key: String) -> Bool { UserDefaults.standard.object(forKey: key) as? Bool ?? true }
    static var callOuts: Bool { on(callOutsKey) }
    static var voiceCommands: Bool { on(voiceCommandsKey) }
    static var beastPops: Bool { on(beastPopsKey) }
    /// 0.7 (the owner's wish): one loudness each for the voice, the tones and the background sound, 0…1.
    static let voiceVolumeKey = "volumeVoice"
    static let tonesVolumeKey = "volumeTones"
    static let soundVolumeKey = "volumeSound"
    private static func level(_ key: String) -> Float {
        let v = UserDefaults.standard.object(forKey: key) as? Double ?? 1
        return Float(min(max(v, 0), 1))
    }
    /// The shouts and the call-outs.
    static var voiceVolume: Float { level(voiceVolumeKey) }
    /// The beep after a shout, the happy tones, the beep after a voice command.
    static var tonesVolume: Float { level(tonesVolumeKey) }
    /// The list's background sound (rain, drums, clock, heartbeat).
    static var soundVolume: Float { level(soundVolumeKey) }
    /// Never any sound, microphone or music in a test or picture run.
    static var quiet: Bool { ProcessInfo.processInfo.arguments.contains("-uiTesting") }
}
