import Foundation

/// 0.7: a list sent to a friend — as plain text, or as a small ".beastlist" file. Files from others are untrusted.
public enum ListShare {
    public static let maxBytes = 20_000

    public struct Received: Equatable, Sendable {
        public var draft: ListDraft
        /// nil when the file named no colour.
        public var paint: Int?
        public var sound: String
        public var hard: Bool
    }

    /// Only name, colour, sound, hard mode and the tasks — no ids, times, calendar or playlist.
    public static func encode(_ list: BeastList) -> Data {
        let tasks: [[String: Any]] = list.tasks.map { ["name": $0.name, "minutes": $0.minutes] }
        let obj: [String: Any] = ["beastlist": 1, "name": list.name, "paint": list.paint, "sound": list.sound,
                                  "hard": list.hard, "tasks": tasks]
        return (try? JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys])) ?? Data()
    }

    public static func decode(_ data: Data) -> Received? {
        guard data.count <= maxBytes,
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (root["beastlist"] as? Int) == 1,
              let tasks = root["tasks"] as? [Any] else { return nil }
        var items: [ListDraft.Item] = []
        for case let t as [String: Any] in tasks {
            guard let n = t["name"] as? String else { continue }
            let m = (t["minutes"] as? Int) ?? ListDraft.defaultMinutes
            items.append(.init(n, m))
            if items.count > 200 { break }   // far more than a list holds; the rest only counts as left out
        }
        let draft = ListDraft(name: root["name"] as? String ?? "", items: items)
        guard !draft.isEmpty else { return nil }
        let paint = (root["paint"] as? Int).map { min(max($0, 0), 6) }
        let sound = BackSound.of(root["sound"] as? String)
        return Received(draft: draft, paint: paint, sound: sound.rawValue, hard: (root["hard"] as? Bool) ?? false)
    }

    /// Plain words anyone can read.
    public static func text(_ list: BeastList) -> String {
        let total = list.tasks.reduce(0) { $0 + $1.minutes }
        var lines = ["\(list.name) — \(total) min"]
        for (i, t) in list.tasks.enumerated() { lines.append("\(i + 1). \(t.name) · \(t.minutes) min") }
        return lines.joined(separator: "\n") + "\n\nFrom Beast Mode"
    }

    /// A file name safe on every system.
    public static func fileName(_ list: BeastList) -> String {
        let clean = list.name.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (clean.isEmpty ? "List" : String(clean.prefix(60))) + ".beastlist"
    }
}
