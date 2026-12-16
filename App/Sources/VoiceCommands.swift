import AVFoundation
import Speech
import BeastCore
#if os(macOS)
import AppKit
#endif

/// 0.7 (pick 10): while a list runs, say "Beast, done", "Beast, skip", "Beast, one more minute", "Beast, pause"
/// or "Beast, continue" (`VoiceWords` finds them; nothing counts without "Beast" first).
/// - Only with Settings › Voice commands on, only while a run is on, only on the run screen with no note or End
///   question open, and only with the app in front — or, with a background sound playing, also with the screen dark.
///   The microphone is OFF the moment the run ends or any of this stops being true.
/// - Words are worked out ON this device only: where that is not possible it does not listen at all.
/// - While the app's own voice or tones sound the microphone is off, and a fresh start follows: it never hears itself.
/// - After each command, every 50 seconds and after each hiccup it starts afresh, so the same words never count twice.
///   Five hiccups in a row: it gives up for this run and says so.
/// - The iPhone's sound setting is `SoundDesk`'s: it keeps the iPhone's own microphone, so AirPods stay in full-quality music.
/// - Time limit (0.7 review): paused more than 10 minutes, or the task more than 10 minutes over its time, it stops
///   ("Voice commands stopped — tap Resume or Done to listen again") until the next Resume, Done or task. One 30-second
///   check while a run is on; the same check stops the background loop after 10 minutes paused. On the Mac it also
///   stops while the app is not in front.
/// Never in test runs.
@MainActor
final class VoiceCommands: ObservableObject, RunListener {
    static let shared = VoiceCommands()

    /// What the run screen says under the buttons.
    enum State: Equatable { case off, listening, notAllowed, notAvailable, notOnDevice, stopped }
    @Published private(set) var state: State = .off

    private var screenAllows = false
    private var gaveUp = false
    /// This device cannot work out words on its own: remembered for the whole launch, shown only on the run screen.
    private var deviceCannot = false
    /// Paused too long or too far over its time: off until the next Resume, Done or task.
    private var timedOut = false
    /// The one 30-second check while a run is on.
    private var checker: Timer?
    /// The time limit counts from here at the earliest (moved on by every Resume, Done or new task).
    private var countFrom = Date.distantPast
    /// Paused or over its time for longer than this: the microphone goes off.
    static let limit: TimeInterval = 600
    private var asking = false
    /// The app's own voice or tones are sounding.
    private var muted = false

    private var engine = AVAudioEngine()
    private var engineOn = false
    private let feed = Feed()
    private var recognizer: SFSpeechRecognizer?
    private var task: SFSpeechRecognitionTask?
    /// Answers from an older request are ignored.
    private var generation = 0
    private var requestStarted = Date()
    private var errors = 0
    private var refresher: Timer?
    private var observer: NSObjectProtocol?

    private init() {
        observer = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main) { n in
            let from = n.object as AnyObject?
            MainActor.assumeIsolated { VoiceCommands.shared.engineChanged(from) }
        }
        #if os(macOS)
        for name in [NSApplication.didBecomeActiveNotification, NSApplication.didResignActiveNotification] {
            _ = NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { VoiceCommands.shared.update() }
            }
        }
        #endif
    }

    private var appInFront: Bool {
        #if os(macOS)
        return NSApplication.shared.isActive
        #else
        return true
        #endif
    }

    private var wanted: Bool {
        screenAllows && AppHandles.runs?.run != nil && Prefs.voiceCommands && !Prefs.quiet && !gaveUp && !deviceCannot
            && !timedOut && appInFront
    }

    /// Paused more than 10 minutes, or the task that is on more than 10 minutes over its time.
    private func tooLong(_ run: ActiveRun, now: Date = Date()) -> Bool {
        if let p = run.pausedAt { return now.timeIntervalSince(max(p, countFrom)) > Self.limit }
        guard let end = run.stepEnd, now > end else { return false }
        return now.timeIntervalSince(max(end, countFrom)) > Self.limit
    }

    /// Resume, Done or a new task: listening may start again, and the 10 minutes count afresh.
    private func listenAgain() {
        countFrom = Date()
        guard timedOut else { return }
        timedOut = false
        update()
    }

    // MARK: - The run

    func runStarted(_ run: ActiveRun) { gaveUp = false; errors = 0; timedOut = false; countFrom = Date(); startChecking() }

    /// The next task (after Done or Skip): listening may start again.
    func stepStarted(_ run: ActiveRun, after outcome: TaskResult.Outcome) { listenAgain() }

    /// Resumed or a minute added: listening may start again. A pause alone changes nothing.
    func runChanged(_ run: ActiveRun) { if !run.isPaused { listenAgain() } }

    func runEnded(_ record: RunRecord, completed: Bool) {
        stopChecking()
        stopListening()
        screenAllows = false
        timedOut = false
        if state != .notAllowed { state = .off }
    }

    /// From the run screen (beside the nod): may it listen now?
    func screen(allows: Bool) {
        screenAllows = allows
        if AppHandles.runs?.run != nil { startChecking() }   // also a run restored after the app was closed
        update()
    }

    private func startChecking() {
        guard checker == nil, !Prefs.quiet else { return }
        let t = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { _ in
            Task { @MainActor in VoiceCommands.shared.check() }
        }
        t.tolerance = 5
        checker = t
    }

    private func stopChecking() { checker?.invalidate(); checker = nil }

    /// Every 30 seconds while a run is on: the time limit for the microphone and the background loop.
    private func check() {
        guard let run = AppHandles.runs?.run else { stopChecking(); return }
        if let p = run.pausedAt, Date().timeIntervalSince(p) > Self.limit { BackgroundSound.shared.longPause(run) }
        if !timedOut, tooLong(run) { update() }
    }

    private func update() {
        if !timedOut, let run = AppHandles.runs?.run, tooLong(run) { timedOut = true }
        if deviceCannot {
            stopListening()
            state = Prefs.voiceCommands && !Prefs.quiet ? .notOnDevice : .off
            return
        }
        guard wanted else {
            stopListening()
            if timedOut, Prefs.voiceCommands, !Prefs.quiet, !gaveUp, AppHandles.runs?.run != nil, state != .notAllowed {
                state = .stopped
            } else if state == .listening || state == .stopped || !Prefs.voiceCommands {
                state = .off
            }
            return
        }
        let speech = SFSpeechRecognizer.authorizationStatus()
        let mic = AVAudioApplication.shared.recordPermission
        if speech == .denied || speech == .restricted || mic == .denied { stopListening(); state = .notAllowed; return }
        if speech == .notDetermined || mic == .undetermined { ask(); return }
        startListening()
    }

    /// The first time: asks for speech, then for the microphone.
    private func ask() {
        guard !asking else { return }
        asking = true
        Self.askBoth {
            Task { @MainActor in
                VoiceCommands.shared.asking = false
                VoiceCommands.shared.update()
            }
        }
    }

    // MARK: - Listening

    private func startListening() {
        if recognizer == nil { recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US")) }
        guard let rec = recognizer, rec.supportsOnDeviceRecognition else {
            // Never send a 45-minute run's sound to a server: no listening at all. Remembered for this launch;
            // the run screen says it (no message at every start).
            deviceCannot = true
            stopListening()
            state = .notOnDevice
            return
        }
        state = .listening
        guard !muted, !SoundDesk.shared.interrupted else { return }   // starts once the voice is done
        if !engineOn {
            guard startEngine() else {
                errors += 1
                if errors >= 5 { giveUp("Voice commands stopped: the microphone did not start.") } else { retryLater() }
                return
            }
        }
        if task == nil { newRequest() }
    }

    private func startEngine() -> Bool {
        SoundDesk.shared.setMic(true)            // the session is set for the microphone before it starts
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { return false }
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.tap(feed))
        engine.prepare()
        do { try engine.start() } catch { input.removeTap(onBus: 0); return false }
        engineOn = true
        return true
    }

    /// Engine off, request ended. `keepMic`: the session stays set for the microphone (the voice is only
    /// speaking for a moment — switching the session back and forth then would move the sound around).
    private func stopEngine(keepMic: Bool) {
        refresher?.invalidate(); refresher = nil
        generation += 1
        task?.cancel(); task = nil
        feed.take()?.endAudio()
        if engineOn {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
            engineOn = false
        }
        if !keepMic { SoundDesk.shared.setMic(false) }
    }

    private func stopListening() { stopEngine(keepMic: false) }

    /// A fresh request: what was heard before can never count again.
    private func newRequest() {
        generation += 1
        task?.cancel(); task = nil
        feed.take()?.endAudio()
        guard engineOn, let rec = recognizer else { return }
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        req.requiresOnDeviceRecognition = true
        req.addsPunctuation = false
        req.contextualStrings = ["Beast", "Beast, done", "Beast, skip", "Beast, one more minute", "Beast, pause", "Beast, continue"]
        feed.put(req)
        requestStarted = Date()
        task = rec.recognitionTask(with: req, resultHandler: Self.answer(generation))
        refresher?.invalidate()
        refresher = Timer.scheduledTimer(withTimeInterval: 50, repeats: false) { _ in
            Task { @MainActor in VoiceCommands.shared.refresh() }
        }
    }

    /// Every 50 seconds: a fresh request (a long one gets slow); it ran fine, so the hiccup count starts again.
    private func refresh() { if engineOn, !muted { errors = 0; newRequest() } }

    private func heard(_ gen: Int, text: String?, final: Bool, failed: Bool) {
        guard gen == generation, engineOn, !muted else { return }
        if let text, let command = VoiceWords.command(in: text) {
            errors = 0
            newRequest()          // before acting: the action may make the voice speak, which stops the microphone
            act(command)
            return
        }
        if failed {
            // A request that ran a while and then ended (long silence) is not a real hiccup.
            if Date().timeIntervalSince(requestStarted) > 5 { errors = 0 } else { errors += 1 }
            if errors >= 5 { giveUp("Voice commands stopped: the words could not be worked out."); return }
            task = nil; feed.take()?.endAudio()
            retryLater()
            return
        }
        if final { newRequest() }
    }

    /// A small back-off, longer after each hiccup in a row.
    private func retryLater() {
        let gen = generation
        let wait = UInt64(max(errors, 1)) * 700_000_000
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: wait)
            guard gen == self.generation, self.wanted, !self.muted, !SoundDesk.shared.interrupted else { return }
            if self.engineOn { self.newRequest() } else { self.startListening() }
        }
    }

    private func giveUp(_ why: String) {
        let first = !gaveUp
        gaveUp = true
        stopListening()
        state = .notAvailable
        if first { AppHandles.store?.say(why) }
    }

    /// Carries out a command once — the same way the buttons do.
    private func act(_ command: VoiceWords.Command) {
        guard let runs = AppHandles.runs, let run = runs.run else { return }
        switch command {
        case .done: runs.done()
        case .skip:
            if run.isHard { AppHandles.store?.say("Hard mode: no Skip."); return }
            runs.skip()
        case .addMinute: runs.addMinute()
        case .pause:
            if run.isHard { AppHandles.store?.say("Hard mode: no Pause."); return }
            guard !run.isPaused else { return }      // "pause" never resumes
            runs.pauseOrResume()
        case .resume:
            guard run.isPaused else { return }       // "continue" never pauses
            runs.pauseOrResume()
        }
        Shout.shared.confirm()   // a soft low note — unless the shout or the happy tones already answer
    }

    // MARK: - Told by the desk

    /// The app's own voice or tones: microphone off now, a fresh start once they are done.
    func voiceSounding(_ on: Bool) {
        muted = on
        if on {
            if engineOn || task != nil { stopEngine(keepMic: true) }
        } else {
            // A moment later: when the run just ended, it is gone by then and the microphone stays off.
            Task { @MainActor in
                guard !self.muted, !SoundDesk.shared.interrupted else { return }
                self.update()
            }
        }
    }

    func interrupted() { stopListening() }
    func afterInterruption() { update() }

    func servicesReset() {
        stopListening()
        engine = AVAudioEngine()
        update()
    }

    /// The sound route changed under the running engine (headphones in or out): it has stopped; start it again.
    private func engineChanged(_ from: AnyObject?) {
        guard from === engine, engineOn else { return }
        stopEngine(keepMic: true)
        errors += 1
        if errors >= 5 { giveUp("Voice commands stopped: the microphone kept changing."); return }
        retryLater()
    }

    // MARK: - Off the main thread

    /// The microphone's sound goes to whichever request is current (called on the audio thread).
    nonisolated private static func tap(_ feed: Feed) -> AVAudioNodeTapBlock {
        { buffer, _ in feed.append(buffer) }
    }

    nonisolated private static func askBoth(_ done: @escaping @Sendable () -> Void) {
        SFSpeechRecognizer.requestAuthorization { _ in
            AVAudioApplication.requestRecordPermission { _ in done() }
        }
    }

    nonisolated private static func answer(_ gen: Int) -> (SFSpeechRecognitionResult?, Error?) -> Void {
        { result, error in
            let text = result?.bestTranscription.formattedString
            let final = result?.isFinal ?? false
            let failed = error != nil
            Task { @MainActor in VoiceCommands.shared.heard(gen, text: text, final: final, failed: failed) }
        }
    }

    /// The current request, safe to reach from the audio thread.
    final class Feed: @unchecked Sendable {
        private let lock = NSLock()
        private var request: SFSpeechAudioBufferRecognitionRequest?
        func put(_ r: SFSpeechAudioBufferRecognitionRequest) { lock.lock(); request = r; lock.unlock() }
        func take() -> SFSpeechAudioBufferRecognitionRequest? { lock.lock(); defer { lock.unlock() }; let r = request; request = nil; return r }
        func append(_ b: AVAudioPCMBuffer) { lock.lock(); let r = request; lock.unlock(); r?.append(b) }
    }
}
