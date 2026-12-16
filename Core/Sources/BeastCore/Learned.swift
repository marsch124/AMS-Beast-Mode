import Foundation

/// 0.7: how long a task really takes the owner, learned from the Beast Modes he ran.
public enum Learned {
    /// The real minutes of `task` in list `listID`, or nil when there is nothing to tell.
    /// Looks at this list's finished runs (not removed), newest first; takes the results with the same task name
    /// (trimmed, case ignored) that were Done (not skipped) and took at least 20 s; the newest 5 of them; needs 3.
    /// The middle value of their real seconds, rounded UP to whole minutes, 1…120 — only when it differs from `planned`.
    public static func minutes(task name: String, planned: Int, listID: UUID, runs: [RunRecord]) -> Int? {
        let key = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !key.isEmpty else { return nil }
        let seconds = runs.filter { $0.listID == listID && !$0.isRemoved }
            .sorted { $0.startedAt > $1.startedAt }
            .flatMap { run in
                run.results.filter {
                    $0.outcome == .done && $0.actualSeconds >= 20
                        && $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == key
                }.map(\.actualSeconds)
            }
            .prefix(5)
        guard seconds.count >= 3 else { return nil }
        let sorted = seconds.sorted()
        let mid = sorted.count / 2
        let median = sorted.count % 2 == 1 ? Double(sorted[mid]) : Double(sorted[mid - 1] + sorted[mid]) / 2
        let result = min(Limits.maxMinutes, max(1, Int((median / 60).rounded(.up))))
        return result == planned ? nil : result
    }
}
