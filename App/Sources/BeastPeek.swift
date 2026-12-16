import SwiftUI
import BeastCore

/// 0.7: the beast pops up now and then — after some Dones, after a long pause, when a list ran to its end, and
/// once a day when the app opens. When is decided by `PeekRule` (Core); this only keeps the clock.
@MainActor
final class BeastPeek: ObservableObject, RunListener {
    static let shared = BeastPeek()

    /// The beast on screen now; nil = none.
    @Published private(set) var mood: PeekMood?
    /// A picture state: the beast stays and does not move.
    let held: Bool

    private var last: Date?
    private var hideWork: Task<Void, Never>?
    private var yawnWork: Task<Void, Never>?
    private var yawnPausedAt: Date?
    /// The opening screen is gone (later returns to the app may wink too).
    private var opened = false
    private static let winkKey = "beastPeekWinkDay"

    private init() {
        // Pictures only: "-show:beast-nod", "-show:beast-yawn", "-show:beast-roar", "-show:beast-wink".
        if let key = RunMode.showKey, key.hasPrefix("beast-"), let m = PeekMood(rawValue: String(key.dropFirst(6))) {
            mood = m; held = true
        } else {
            held = false
        }
    }

    /// Shows the beast if the rules allow it now.
    func pop(_ m: PeekMood) {
        guard !held else { return }
        let now = Date()
        guard PeekRule.mayShow(now: now, last: last, switchOn: Prefs.beastPops, testRun: Prefs.quiet) else { return }
        last = now
        mood = m
        hideWork?.cancel()
        hideWork = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(m.holdSeconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.mood = nil
        }
    }

    // MARK: What the run centre tells it

    func runStarted(_ run: ActiveRun) { stopYawn() }

    func stepStarted(_ run: ActiveRun, after outcome: TaskResult.Outcome) {
        let done = run.steps.filter { $0.outcome == .done }.count
        if PeekRule.peeksAfterStep(doneSoFar: done, outcome: outcome) { pop(.nod) }
    }

    func runChanged(_ run: ActiveRun) {
        guard let pausedAt = run.pausedAt else { stopYawn(); return }
        // Once per pause: a minute added while paused does not start the wait again.
        guard yawnPausedAt != pausedAt else { return }
        stopYawn()
        yawnPausedAt = pausedAt
        let wait = max(0, PeekRule.yawnDue(pausedAt: pausedAt).timeIntervalSinceNow)
        yawnWork = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            guard !Task.isCancelled, AppHandles.runs?.run?.pausedAt == pausedAt else { return }
            self?.pop(.yawn)
        }
    }

    func runEnded(_ record: RunRecord, completed: Bool) {
        stopYawn()
        guard let m = PeekRule.moodAtEnd(completed: completed) else { return }
        // A moment later, so the summary is in place first.
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            self?.pop(m)
        }
    }

    private func stopYawn() { yawnWork?.cancel(); yawnWork = nil; yawnPausedAt = nil }

    // MARK: Opening the app

    /// The opening screen is gone (RootView calls this when its splash closes), or the app came back to the front after that.
    func appOpened() {
        opened = true
        let today = Moment.localDay()
        guard PeekRule.winks(today: today, lastWinkDay: UserDefaults.standard.string(forKey: Self.winkKey), runIsOn: AppHandles.runs?.run != nil),
              PeekRule.mayShow(now: Date(), last: last, switchOn: Prefs.beastPops, testRun: Prefs.quiet) else { return }
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard let self, AppHandles.runs?.run == nil, AppHandles.runs?.finished == nil else { return }
            UserDefaults.standard.set(today, forKey: Self.winkKey)
            self.pop(.wink)
        }
    }

    /// Back in front: winks only once the opening screen has been passed in this launch.
    func cameToFront() { if opened { appOpened() } }
}

/// Lies over every screen; draws the beast when it pops up. Taps always go through it (RootView turns hit testing off).
/// Top right, under the list's name: never over the big DONE button or the clock's numbers.
struct BeastPeekLayer: View {
    @ObservedObject private var peek = BeastPeek.shared
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.scenePhase) private var phase

    var body: some View {
        // 0.7 picture round: bottom left, where no list card, task name or main button sits (it covered the
        // lists' Start and the task's name at the top right). Taps go through it.
        ZStack(alignment: .bottomLeading) {
            Color.clear
            if let mood = peek.mood {
                HStack(alignment: .center, spacing: -2) {
                    BeastFace(mood).frame(width: 84, height: 84)
                        .rotationEffect(.degrees(10))
                    Text(mood.word)
                        .font(Look.heavy(20)).foregroundStyle(Look.text).lineLimit(1).fixedSize()
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Look.card, in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Look.field, lineWidth: 1))
                        .offset(y: -18)
                }
                .padding(.bottom, 4)
                .offset(x: -6)
                .transition(calm || peek.held ? .opacity : .move(edge: .leading).combined(with: .opacity))
                .accessibilityElement(children: .combine)
                .accessibilityLabel(mood.word)
                .accessibilityIdentifier("beastPeek-\(mood.rawValue)")
            }
        }
        .animation(calm ? .easeInOut(duration: 0.25) : .snappy(duration: 0.35), value: peek.mood)
        .onAppear { if !Splash.wanted { peek.appOpened() } }   // no opening screen: the app is open now
        .onChange(of: phase) { _, p in if p == .active { peek.cameToFront() } }
        // The proof photos of removed Beast Modes are cleared once the store has read its file (see ProofPhoto.swift).
        .task { await ProofPhotoTidy.runOnceWhenLoaded() }
    }
}
