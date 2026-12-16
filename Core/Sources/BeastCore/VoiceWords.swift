import Foundation

/// 0.7 (pick 10): finds a spoken command in what the microphone heard while a list runs.
/// A command only counts right after the wake word "Beast" or "Beasts" — at most four words after it.
/// What the recogniser may hear instead (best, bees, beat) counts only when the command is the very next word
/// ("best done" counts, "the best thing I've ever done" does not). Only the LAST wake word in the text counts.
/// Without the wake word nothing ever counts: the app's own shouts say "I stop when I'm done", and music has words.
public enum VoiceWords {
    public enum Command: Equatable, Sendable { case done, skip, addMinute, pause, resume }

    public static let wakeWords: Set<String> = ["beast", "beasts"]
    /// Words the recogniser may hear instead of "Beast": they count only with the command right after them.
    public static let lookAlikes: Set<String> = ["best", "bees", "beat"]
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
        let wake = words.indices.last { i in
            if wakeWords.contains(words[i]) { return true }
            return lookAlikes.contains(words[i]) && commandStarting(at: 0, in: Array(words[(i + 1)...])) != nil
        }
        guard let wake else { return nil }
        let after = Array(words[(wake + 1)...].prefix(reach))
        let starts = wakeWords.contains(words[wake]) ? Array(after.indices) : [0]
        for start in starts {
            if let command = commandStarting(at: start, in: after) { return command }
        }
        return nil
    }

    /// The command whose words begin exactly at `start` in `words`, if any.
    static func commandStarting(at start: Int, in words: [String]) -> Command? {
        for (command, phrase) in phrases where start + phrase.count <= words.count {
            if Array(words[start..<(start + phrase.count)]) == phrase { return command }
        }
        return nil
    }
}
