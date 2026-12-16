#if canImport(ActivityKit) && os(iOS)
import ActivityKit
import Foundation

/// What the iPhone's Lock Screen clock is told about the running Beast Mode.
struct BeastActivityAttributes: ActivityAttributes {
    /// The part that changes with every tick-off, pause and "more time".
    struct ContentState: Codable, Hashable {
        var taskName: String
        /// 1 = the first task.
        var taskNumber: Int
        /// When the task's time is up. nil = paused.
        var stepEnd: Date?
        /// Seconds left, shown as fixed words while paused (below zero = over its time).
        var remainingWhenPaused: Int
        var nextName: String?
    }

    var listName: String
    /// Which of the seven colours (0…6).
    var paint: Int
    var taskCount: Int
}
#endif
