import Foundation

/// 0.7: a list that is not saved yet — talked in, read off a photo, picked from the ready-made ones, received
/// from a friend or picked from PARAGON. It always opens in the list page first, to be changed and then saved.
public struct ListDraft: Equatable, Sendable {
    public struct Item: Equatable, Sendable {
        public var name: String
        public var minutes: Int
        public init(_ name: String, _ minutes: Int = ListDraft.defaultMinutes) { self.name = name; self.minutes = minutes }
    }
    public static let defaultMinutes = 5
    public static let maxNameLength = 60

    public var name: String
    public var items: [Item]
    /// How many tasks were left out because a list holds seven.
    public var leftOut: Int

    public init(name: String = "", items: [Item] = []) {
        let clean = items.compactMap { i -> Item? in
            let n = ListDraft.tidy(i.name)
            return n.isEmpty ? nil : Item(n, min(max(i.minutes, 1), Limits.maxMinutes))
        }
        self.name = ListDraft.tidy(name)
        self.items = Array(clean.prefix(Limits.maxTasks))
        self.leftOut = max(0, clean.count - Limits.maxTasks)
    }

    /// One line, no line breaks or odd spaces, at most 60 letters.
    public static func tidy(_ s: String) -> String {
        let one = s.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ")
        return String(one.prefix(maxNameLength))
    }

    public var isEmpty: Bool { items.isEmpty }

    /// The list the list page opens with: new ids, no start time, nothing saved yet.
    public func list(paint: Int) -> BeastList {
        BeastList(name: name, paint: paint, tasks: items.isEmpty ? [BeastTask()] : items.map { BeastTask(name: $0.name, minutes: $0.minutes) })
    }
}

/// 0.7: the background sounds a list can run with. Made from plain sound waves in the app (no sound files).
public enum BackSound: String, CaseIterable, Sendable {
    case none = "", rain, drums, clock, heartbeat
    public var title: String {
        switch self {
        case .none: return "None"
        case .rain: return "Rain"
        case .drums: return "Drums"
        case .clock: return "Ticking clock"
        case .heartbeat: return "Heartbeat"
        }
    }
    public static func of(_ raw: String?) -> BackSound { BackSound(rawValue: raw ?? "") ?? .none }
}
