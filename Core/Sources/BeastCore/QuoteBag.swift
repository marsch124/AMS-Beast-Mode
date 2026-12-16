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

    private var left: [String] = []
    private var last: String?

    public init() {}

    /// The next shout. `shuffle` is replaceable so tests can fix the order.
    public mutating func next(shuffle: ([String]) -> [String] = { $0.shuffled() }) -> String {
        if left.isEmpty {
            left = shuffle(Self.quotes)
            if left.count > 1, left.first == last { left.swapAt(0, left.count - 1) }
        }
        let q = left.removeFirst()
        last = q
        return q
    }
}
