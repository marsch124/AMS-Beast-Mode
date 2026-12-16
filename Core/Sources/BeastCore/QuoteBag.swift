import Foundation

/// The seven shouts read out loud when a task starts (the owner's list, 16 Dec 2026).
/// Drawn like cards from a shuffled bag: every shout comes once before any comes again,
/// and a new bag never starts with the shout that just ended the old one.
public struct QuoteBag: Sendable {
    public static let quotes = [
        "Who's gonna carry the boat?",
        "Who's gonna carry the broom?",
        "Move! Are you a punk ass bitch?",
        "They don't know me.",
        "Stay hard, mother fucker!",
        "You're only at 40% of your limit.",
        "I don't stop when I'm tired. I stop when I'm done.",
    ]

    /// 0.6.3: what is said when a task starts — the task's name first, then the shout: "Make the bed. Stay hard!"
    public static func spoken(task: String, quote: String) -> String {
        var name = task.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return quote }
        guard !quote.isEmpty else { return name }
        if let last = name.last, !".!?".contains(last) { name += "." }
        return "\(name) \(quote)"
    }

    /// 0.7: the owner can change the shouts (Settings › Voice › Your shouts).
    public static let maxShouts = 30
    public static let maxLength = 120
    /// Tidied for keeping: one line each, no empty ones, no doubles, at most 30 of at most 120 letters.
    public static func clean(_ list: [String]) -> [String] {
        var out: [String] = []
        for s in list {
            let one = String(s.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ").prefix(maxLength))
            if !one.isEmpty, !out.contains(one) { out.append(one) }
        }
        return Array(out.prefix(maxShouts))
    }

    private var all: [String]
    private var left: [String] = []
    private var last: String?

    public init(quotes: [String] = QuoteBag.quotes) { all = quotes }

    /// Takes a changed list of shouts; the bag starts anew only when the list really changed.
    public mutating func use(_ quotes: [String]) {
        guard quotes != all else { return }
        all = quotes; left = []
    }

    /// The next shout; "" when the owner removed them all. `shuffle` is replaceable so tests can fix the order.
    public mutating func next(shuffle: ([String]) -> [String] = { $0.shuffled() }) -> String {
        guard !all.isEmpty else { return "" }
        if left.isEmpty {
            left = shuffle(all)
            if left.count > 1, left.first == last { left.swapAt(0, left.count - 1) }
        }
        let q = left.removeFirst()
        last = q
        return q
    }
}
