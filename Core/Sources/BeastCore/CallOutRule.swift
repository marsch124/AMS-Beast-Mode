import Foundation

/// 0.7 (pick 12): what the voice says while a task runs.
public enum CallOut: Hashable, Sendable {
    case halfway, oneMinute
    public var line: String {
        switch self {
        case .halfway: return "Halfway."
        case .oneMinute: return "One minute left."
        }
    }
}

/// When "Halfway" and "One minute left" are due.
/// - "Halfway" once, when half the planned time is used — only for tasks of 4 minutes or more.
/// - "One minute left" once, when 60 seconds or less are left — only for tasks of 3 minutes or more.
/// - Nothing once the task is over its time.
/// - If both would come within 20 seconds of each other, only "One minute left".
/// - Each is said only within 20 seconds of its moment: a phone that wakes up late never says it wrong.
/// - After "+1 MIN" the planned time grows: "One minute left" can come again once it is true again (`kept`).
public enum CallOutRule {
    /// How late a call-out may still be said, in seconds.
    public static let window = 20

    public static func due(planned: Int, elapsed: Int, said: Set<CallOut>) -> CallOut? {
        let left = planned - elapsed
        guard left > 0 else { return nil }
        let minutePoint = planned - 60
        if planned >= 180, left <= 60, !said.contains(.oneMinute), elapsed - minutePoint <= window {
            return .oneMinute
        }
        let halfPoint = planned / 2
        if planned >= 240, elapsed >= halfPoint, !said.contains(.halfway), elapsed - halfPoint <= window,
           minutePoint - elapsed > window {    // "One minute left" is not about to come
            return .halfway
        }
        return nil
    }

    /// `said`, with "One minute left" forgotten once more than a minute is left again (after "+1 MIN").
    public static func kept(planned: Int, elapsed: Int, said: Set<CallOut>) -> Set<CallOut> {
        planned - elapsed > 60 ? said.subtracting([.oneMinute]) : said
    }
}
