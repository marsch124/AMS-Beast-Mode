import Foundation

/// 0.7: today's actions as PARAGON leaves them in its small snapshot file (`widget-snapshot.json`).
/// Read-only and tolerant: only `items[].title` is needed; everything else is ignored.
public enum ParagonToday {
    public static let fileName = "widget-snapshot.json"
    public static let maxBytes = 200_000
    public static let maxItems = 8

    public struct Action: Equatable, Sendable {
        public var title: String
        public var note: String
        public var due: String
        public init(title: String, note: String = "", due: String = "") { self.title = title; self.note = note; self.due = due }
    }

    /// nil = the file cannot be read; [] = nothing for today.
    public static func parse(_ data: Data) -> [Action]? {
        guard data.count <= maxBytes,
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let items = root["items"] as? [Any] else { return nil }
        var out: [Action] = []
        for case let item as [String: Any] in items {
            guard let raw = item["title"] as? String else { continue }
            let title = ListDraft.tidy(raw)
            if title.isEmpty { continue }
            out.append(Action(title: title,
                              note: ListDraft.tidy(item["noteTitle"] as? String ?? ""),
                              due: ListDraft.tidy(item["dueText"] as? String ?? "")))
            if out.count == maxItems { break }
        }
        return out
    }
}
