import Foundation

/// A note for PARAGON's Inbox, written straight into PARAGON's waiting list (`capture-outbox.jsonl` in the
/// shared box `group.com.schabbauer.amspara`), so PARAGON does not open (0.6.1, the owner's wish).
/// The same line PARAGON's own Share button and AMS Seedboard write; PARAGON files it when it next opens.
public enum ParagonLine {
    public static let fileName = "capture-outbox.jsonl"

    /// PARAGON reads each line as its `CaptureItem`: id, text, target, asTask, createdAt.
    public struct Waiting: Codable, Equatable, Sendable {
        public enum Target: Codable, Equatable, Sendable { case inbox, today, note(path: String) }
        public var id: UUID
        public var text: String
        public var target: Target
        public var asTask: Bool
        public var createdAt: Date
    }

    /// The note with the list and the task it came from added by itself:
    /// "Buy new sponges — Beast Mode: Noon attack · Take out the dishes".
    public static func text(note: String, list: String, task: String) -> String {
        let note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let list = list.trimmingCharacters(in: .whitespacesAndNewlines)
        let task = task.trimmingCharacters(in: .whitespacesAndNewlines)
        let from = [list, task].filter { !$0.isEmpty }.joined(separator: " · ")
        return from.isEmpty ? note : "\(note) — Beast Mode: \(from)"
    }

    /// One line of the file: JSON, dates as ISO 8601, ending in a line break.
    public static func data(note: String, list: String, task: String, now: Date, id: UUID = UUID()) throws -> Data {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        var d = try e.encode(Waiting(id: id, text: text(note: note, list: list, task: task), target: .inbox, asTask: true, createdAt: now))
        d.append(0x0A)
        return d
    }
}
