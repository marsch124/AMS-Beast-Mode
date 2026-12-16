import Foundation

/// 0.7 (pick 10): finds a spoken command in what the microphone heard while a list runs.
/// A command only counts right after the wake word "Beast" (or what the recogniser may hear instead:
/// beasts, best, bees, beat) — at most four words after it. Only the LAST wake word in the text counts.
/// Without the wake word nothing ever counts: the app's own shouts say "I stop when I'm done", and music has words.
public enum VoiceWords {
    public enum Command: Equatable, Sendable { case done, skip, addMinute, pause, resume }

    public static let wakeWords: Set<String> = ["beast", "beasts", "best", "bees", "beat"]
    /// How many words after the wake word a command may start and end in.
    public static let reach = 4

    /// Each command and the words that say it, checked in this order at each place.
    static let phrases: [(Command, [String])] = [
        (.addMinute, ["one", "more", "minute"]), (.addMinute, ["1", "more", "minute"]),
        (.addMinute, ["another", "minute"]), (.addMinute, ["more", "time"]),
        (.addMinute, ["add", "a", "minute"]), (.addMinute, ["add", "one", "minute"]), (.addMinute, ["add", "1", "minute"]),
        (.done, ["done"]), (.done, ["finished"]), (.done, ["next", "one"]),
        (.skip, ["skip"]),
        (.pause, ["pause"]), (.pause, ["wait"]),
        (.resume, ["continue"]), (.resume, ["resume"]), (.resume, ["go", "on"]),
    ]

    public static func command(in text: String) -> Command? {
        let words = text.lowercased()
            .replacingOccurrences(of: "’", with: "").replacingOccurrences(of: "'", with: "")
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        guard let wake = words.lastIndex(where: { wakeWords.contains($0) }) else { return nil }
        let after = Array(words[(wake + 1)...].prefix(reach))
        for start in after.indices {
            for (command, phrase) in phrases where start + phrase.count <= after.count {
                if Array(after[start..<(start + phrase.count)]) == phrase { return command }
            }
        }
        return nil
    }
}
