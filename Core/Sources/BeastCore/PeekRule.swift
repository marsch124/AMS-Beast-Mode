import Foundation

/// 0.7: the beast that pops up now and then — when it may, and what it says. "Now and then", never nagging.
public enum PeekMood: String, CaseIterable, Sendable {
    case nod, yawn, roar, wink

    /// The short word in the bubble beside it.
    public var word: String {
        switch self {
        case .nod: return "NICE."
        case .yawn: return "STILL THERE?"
        case .roar: return "BEAST!"
        case .wink: return "LET'S GO."
        }
    }
    /// How long it stays on screen, in seconds.
    public var holdSeconds: Double { self == .roar ? 2.6 : 1.8 }
}

public enum PeekRule {
    /// Never two pop-ups closer together than this.
    public static let gapSeconds: TimeInterval = 20
    /// A run paused this long gets the yawn (once per pause).
    public static let pauseSeconds: TimeInterval = 120

    /// After a task was ticked: on the 1st Done of a run, then every 3rd (the 4th, 7th, 10th…). Never after Skip.
    /// `doneSoFar` counts the Dones of this run including the one just ticked.
    public static func peeksAfterStep(doneSoFar: Int, outcome: TaskResult.Outcome) -> Bool {
        outcome == .done && doneSoFar >= 1 && (doneSoFar - 1) % 3 == 0
    }

    /// The end of a list: the roar only when it ran to its end (every task Done or Skipped), not after End.
    public static func moodAtEnd(completed: Bool) -> PeekMood? { completed ? .roar : nil }

    /// The general gate: the switch is on, it is not a test run, and the last pop-up is at least 20 s ago.
    public static func mayShow(now: Date, last: Date?, switchOn: Bool, testRun: Bool) -> Bool {
        guard switchOn, !testRun else { return false }
        guard let last else { return true }
        return now.timeIntervalSince(last) >= gapSeconds
    }

    /// Opening the app: the wink at most once per calendar day ("yyyy-MM-dd"), and only when no run is on.
    public static func winks(today: String, lastWinkDay: String?, runIsOn: Bool) -> Bool {
        !runIsOn && lastWinkDay != today
    }

    /// When the yawn is due for a run paused at `pausedAt`.
    public static func yawnDue(pausedAt: Date) -> Date { pausedAt.addingTimeInterval(pauseSeconds) }
}
