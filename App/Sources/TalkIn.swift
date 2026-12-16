import SwiftUI
import AVFoundation
import Speech
import BeastCore

/// 0.7 "Talk it in": say the list; the words appear as they are understood, with a live look at the list they
/// make. DONE TALKING turns them into a draft (`ListWords.fromSpeech`) and calls `onDraft` once — the chooser
/// closes and the draft opens in the list page, to be changed and saved there. Nothing is saved here.
/// The microphone is on only while listening: it goes off on Done, Back, Cancel, leaving the page, the app going
/// to the background, a phone call, and after three minutes.
struct TalkInView: View {
    let onDraft: (ListDraft?) -> Void
    @StateObject private var ear = TalkListener()
    @Environment(\.scenePhase) private var phase
    @State private var sent = false
    private let paint = Paint.of(1)

    static let example = "Morning list. Make the bed, 3 minutes. Push-ups, 5 minutes. Plan the day, 10 minutes."

    var body: some View {
        let draft = ListWords.fromSpeech(ear.heard)
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Say the list's name, then each task and its minutes.").font(.subheadline.weight(.semibold))
                Text("Example: \"Morning list. Make the bed, 3 minutes. Push-ups, 5 minutes.\"")
                    .font(.subheadline).foregroundStyle(Look.soft)
            }
            .foregroundStyle(Look.text).accessibilityIdentifier("talkHowTo")

            if ear.listening || !ear.heard.isEmpty {
                if ear.listening { micMark }
                Text(ear.heard.isEmpty ? "Listening… say the first task." : ear.heard)
                    .font(.body).foregroundStyle(ear.heard.isEmpty ? Look.soft : Look.text)
                    .beastCard(Look.field).accessibilityIdentifier("talkWords")
                preview(draft)
            }

            if let line = ear.problem {
                Text(line).font(.subheadline.weight(.semibold)).foregroundStyle(Look.text)
                    .beastCard().accessibilityIdentifier("talkProblem")
            }

            if ear.sendsToApple && !ear.listening {
                Text("On this device your words go to Apple to be understood.")
                    .font(.footnote).foregroundStyle(Look.soft).accessibilityIdentifier("talkServerNote")
            }

            // Stopped with words heard (by itself, or after three minutes): use them, or talk on.
            let canUse = !ear.listening && !ear.heard.isEmpty
            HStack(spacing: 6) {
                if canUse {
                    Button { done() } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill").font(.system(size: 24, weight: .black))
                            Text("USE THIS LIST").lineLimit(1).minimumScaleFactor(0.6)
                            KeyHint(key: "↩")
                        }
                    }
                    .buttonStyle(SlabButton(Paint.of(3), size: 22, height: 60))
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("talkUse")
                }
                Button { if ear.listening { done() } else { Task { await ear.start() } } } label: {
                    HStack(spacing: 8) {
                        Image(systemName: ear.listening ? "checkmark.circle.fill" : "mic.fill").font(.system(size: 24, weight: .black))
                        Text(ear.listening ? "DONE TALKING" : "START TALKING").lineLimit(1).minimumScaleFactor(0.6)
                        if !canUse { KeyHint(key: "↩") }
                    }
                }
                .buttonStyle(SlabButton(paint, size: canUse ? 22 : 26, height: 60))
                .keyboardShortcut(canUse ? nil : .defaultAction)
                .disabled(ear.starting)
                .accessibilityIdentifier(ear.listening ? "talkDone" : "talkStart")
            }

            if ear.listening || !ear.heard.isEmpty {
                Button { ear.startAgain() } label: {
                    Label("Start again", systemImage: "arrow.counterclockwise").font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.plain).foregroundStyle(Look.rust)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("talkAgain")
            }
        }
        .onAppear {
            ear.onTimeUp = { done() }
            // Picture and test runs: invented words, no microphone, no permission.
            if RunMode.showKey == "talk" { ear.pretend(Self.example) }
        }
        .onDisappear { ear.stop() }
        .onChange(of: phase) { _, now in if now == .background { ear.stop() } }
    }

    /// A big microphone that grows with the sound of the voice.
    private var micMark: some View {
        HStack(spacing: 10) {
            Image(systemName: "mic.fill")
                .font(.system(size: 34, weight: .black)).foregroundStyle(paint.ink)
                .frame(width: 64, height: 64)
                .background(paint.fill, in: Circle())
                .scaleEffect(1 + ear.level * 0.35)
                .animation(.easeOut(duration: 0.12), value: ear.level)
            VStack(alignment: .leading, spacing: 0) {
                Text("LISTENING").font(Look.heavy(24)).foregroundStyle(Look.text)
                Text("Up to 3 minutes. Press Done talking when you are done.").font(.footnote).foregroundStyle(Look.soft)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("talkMic")
    }

    /// What the list will be, worked out from the words so far.
    private func preview(_ d: ListDraft) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text("Your list").beastHeading(Look.blue)
                Spacer()
                Text(d.items.isEmpty ? "No tasks yet" : "\(d.items.count) \(d.items.count == 1 ? "task" : "tasks") · \(d.items.reduce(0) { $0 + $1.minutes }) min")
                    .font(.subheadline.weight(.bold)).foregroundStyle(Look.text).monospacedDigit()
                    .accessibilityIdentifier("talkCount")
            }
            if !d.name.isEmpty {
                Text("Name: \(d.name)").font(.subheadline.weight(.semibold)).foregroundStyle(Look.text)
            }
            ForEach(Array(d.items.enumerated()), id: \.offset) { _, item in
                HStack {
                    Text(item.name).font(.subheadline).foregroundStyle(Look.text).lineLimit(1)
                    Spacer()
                    Text("\(item.minutes) min").font(.subheadline.weight(.semibold)).foregroundStyle(Look.soft).monospacedDigit()
                }
            }
            if d.leftOut > 0 {
                Text("\(d.leftOut) more left out — a list holds \(Limits.maxTasks) tasks.").font(.footnote).foregroundStyle(Look.soft)
            }
        }
        .beastCard()
        .accessibilityIdentifier("talkPreview")
    }

    private func done() {
        guard !sent else { return }
        let text = ear.heard
        ear.stop()
        let d = ListWords.fromSpeech(text)
        if d.isEmpty {
            ear.problem = "I heard no tasks. Try again."
        } else {
            sent = true
            onDraft(d)
        }
    }
}

/// The microphone and the on-device speech recogniser. One request at a time; when the recogniser ends a request
/// by itself, what it heard is kept and a new request goes on listening, up to three minutes in all.
@MainActor
final class TalkListener: ObservableObject {
    @Published private(set) var listening = false
    @Published private(set) var starting = false
    @Published private(set) var heard = ""
    @Published private(set) var level: CGFloat = 0
    @Published var problem: String?
    var onTimeUp: (() -> Void)?

    static let maxSeconds: Double = 180

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private let engine = AVAudioEngine()
    private let box = RequestBox()
    private var task: SFSpeechRecognitionTask?
    private var committed = ""
    private var partial = ""
    private var generation = 0
    private var requestStarted = Date()
    private var quickFailures = 0
    private var limit: Task<Void, Never>?
    private var tapOn = false
    private var sessionTaken = false
    private var pretending = false
    /// Off as soon as the page goes away, so a late permission answer never turns the microphone on.
    private var wanted = false
    private var interruption: NSObjectProtocol?

    /// This device cannot work out words on its own: they go to Apple's servers (still allowed, but said on the page).
    var sendsToApple: Bool { !Prefs.quiet && !(recognizer?.supportsOnDeviceRecognition ?? true) }

    /// Picture and test runs: invented words, shown as if they were being heard.
    func pretend(_ words: String) {
        pretending = true
        listening = true
        committed = words
        heard = words
        level = 0.5
    }

    func start() async {
        guard !listening, !starting else { return }
        problem = nil
        if RunMode.isUITest { pretend(TalkInView.example); return }
        starting = true
        wanted = true
        defer { starting = false }

        let speech = await withCheckedContinuation { (c: CheckedContinuation<SFSpeechRecognizerAuthorizationStatus, Never>) in
            SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0) }
        }
        guard wanted else { return }
        guard speech == .authorized else {
            problem = "Beast Mode may not use speech recognition. Allow it in the system's Settings, under Beast Mode."
            return
        }
        let mic = await AVAudioApplication.requestRecordPermission()
        // Left the page (Back, Cancel, the app in the background) while the question was up: stay off.
        guard wanted else { return }
        guard mic else {
            problem = "Beast Mode may not use the microphone. Allow it in the system's Settings, under Beast Mode."
            return
        }
        guard let recognizer else {
            problem = "Speech recognition does not work in English on this device."
            return
        }
        guard recognizer.isAvailable else {
            problem = "Speech recognition is not available right now. Try again in a moment."
            return
        }

        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        sessionTaken = true
        do {
            try session.setCategory(.record, mode: .measurement, options: [.duckOthers])
            try session.setActive(true)
        } catch {
            problem = "The microphone is busy with something else. Try again in a moment."
            stop()
            return
        }
        interruption = NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: session, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.stop() }
        }
        #endif

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            problem = "No microphone was found."
            stop()
            return
        }
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.tapBlock(box: box) { [weak self] lvl in
            Task { @MainActor in if self?.listening == true { self?.level = lvl } }
        })
        tapOn = true
        engine.prepare()
        do { try engine.start() } catch {
            problem = "The microphone could not be started. Try again in a moment."
            stop()
            return
        }

        // What was heard before stays (listening may have stopped by itself); only "Start again" clears it.
        committed = heard; partial = ""; quickFailures = 0
        listening = true
        newRequest()
        limit = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(Self.maxSeconds * 1_000_000_000))
            guard !Task.isCancelled, let self, self.listening else { return }
            self.onTimeUp?()
        }
    }

    /// Clears what was heard; while listening it goes on listening from scratch.
    func startAgain() {
        problem = nil
        committed = ""; partial = ""; heard = ""
        if pretending { pretending = false; listening = false; level = 0; return }
        if listening { newRequest() }
    }

    /// Microphone off, sound given back. Safe to call more than once.
    func stop() {
        wanted = false
        limit?.cancel(); limit = nil
        generation += 1
        if !partial.isEmpty { commit() }
        pretending = false
        listening = false
        level = 0
        if tapOn { engine.inputNode.removeTap(onBus: 0); tapOn = false }
        if engine.isRunning { engine.stop() }
        box.current?.endAudio()
        box.current = nil
        task?.cancel(); task = nil
        if let i = interruption { NotificationCenter.default.removeObserver(i); interruption = nil }
        if sessionTaken { sessionTaken = false; release() }
    }

    private func newRequest() {
        guard let recognizer else { return }
        generation += 1
        let gen = generation
        box.current?.endAudio()
        task?.cancel()
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        req.addsPunctuation = true
        req.taskHint = .dictation
        if recognizer.supportsOnDeviceRecognition { req.requiresOnDeviceRecognition = true }
        box.current = req
        requestStarted = Date()
        task = recognizer.recognitionTask(with: req, resultHandler: Self.resultBlock { [weak self] text, ended in
            Task { @MainActor in self?.handle(gen, text: text, ended: ended) }
        })
    }

    private func handle(_ gen: Int, text: String?, ended: Bool) {
        guard gen == generation, listening else { return }
        if let text { partial = text; heard = joined() }
        guard ended else { return }
        // The recogniser ended this request by itself: keep what it heard and listen on.
        if partial.isEmpty, Date().timeIntervalSince(requestStarted) < 1 {
            quickFailures += 1
            if quickFailures >= 3 {
                stop()
                problem = "Listening stopped by itself. Press Use this list, or Start talking to go on."
                return
            }
        } else {
            quickFailures = 0
        }
        commit()
        newRequest()
    }

    private func commit() {
        committed = joined()
        partial = ""
        heard = committed
    }

    /// What was heard before, then what is being heard now — with a full stop between, so a task never runs on.
    private func joined() -> String {
        let a = committed.trimmingCharacters(in: .whitespaces), b = partial.trimmingCharacters(in: .whitespaces)
        if a.isEmpty { return b }
        if b.isEmpty { return a }
        let end = a.last.map { ".!?,".contains($0) } ?? false
        return a + (end ? " " : ". ") + b
    }

    /// Gives the sound back the way the shouts do: others' music comes up again, the everyday quiet setting returns.
    private func release(retry: Bool = true) {
        #if os(iOS)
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

    // Built outside the main actor: the microphone and the recogniser call these on their own threads.
    nonisolated private static func tapBlock(box: RequestBox, level: @escaping @Sendable (CGFloat) -> Void) -> AVAudioNodeTapBlock {
        { buffer, _ in
            box.current?.append(buffer)
            guard let data = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
            let n = Int(buffer.frameLength)
            var sum: Float = 0
            for i in 0..<n { sum += data[i] * data[i] }
            let rms = sqrt(sum / Float(n))
            let db = 20 * log10(max(rms, 0.000_01))
            level(CGFloat(min(max((db + 50) / 40, 0), 1)))
        }
    }

    nonisolated private static func resultBlock(_ send: @escaping @Sendable (String?, Bool) -> Void) -> (SFSpeechRecognitionResult?, Error?) -> Void {
        { result, error in
            send(result?.bestTranscription.formattedString, (result?.isFinal ?? false) || error != nil)
        }
    }
}

/// The request the microphone feeds, shared with the microphone's own thread.
final class RequestBox: @unchecked Sendable {
    private let lock = NSLock()
    private var _current: SFSpeechAudioBufferRecognitionRequest?
    var current: SFSpeechAudioBufferRecognitionRequest? {
        get { lock.lock(); defer { lock.unlock() }; return _current }
        set { lock.lock(); _current = newValue; lock.unlock() }
    }
}
