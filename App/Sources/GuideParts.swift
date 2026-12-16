import SwiftUI

// The parts of How it works. Each part is ONE picture of the real screen (asset "guide-<key>", a day and a night
// version) and a few lines of one short sentence each. Where a picture is busy, its lines are numbered to match
// the numbered circles on it (the circles are placed in GuidePictures.swift).

struct GuidePart: Identifiable {
    /// Also the name of the picture: "guide-" + key.
    let key: String
    let title: String
    let symbol: String
    let tint: Color
    let lines: [String]
    /// A busy picture: its lines are numbered (once the picture is there).
    var busy = true
    var macOnly = false
    var id: String { key }
    var pictureName: String { "guide-" + key }
}

enum GuideParts {
    static var all: [GuidePart] {
        let parts = [
            GuidePart(key: "lists", title: "Your lists", symbol: "list.number", tint: Look.rust, lines: [
                "You keep up to seven lists, each in its own colour.",
                "The next start is on top.",
                "Tap a list to change it.",
                "Start runs it at once.",
                "Drag a list to move it.",
                "The gear, down at the right, opens Settings and the Log.",
            ]),
            GuidePart(key: "list", title: "Build a list", symbol: "square.and.pencil", tint: Look.orange, lines: [
                "Give the list a name and pick one of seven colours.",
                "Add up to seven tasks.",
                "Pick the minutes of each task.",
                "Drag the three lines to move a task; the cross removes it.",
                "Cancel leaves the list as it was; Save keeps it.",
            ]),
            GuidePart(key: "list-2", title: "Time, repeat, reminders, Calendar", symbol: "alarm.fill", tint: Look.moss, lines: [
                "Start time says when the list begins and when it ends.",
                "Repeat: Never (one day), Weekly or Monthly.",
                "Weekly: pick the weekdays, every week or every 2nd, 3rd or 4th week.",
                "Monthly: a date, or a weekday such as the first Monday.",
                "Reminders come 10 minutes before and at the start time.",
                "Show in Calendar keeps one event for the list.",
            ]),
            GuidePart(key: "run", title: "Beast Mode running", symbol: "flame.fill", tint: Look.maroon, lines: [
                "The ring shows the time left; its teeth go dark.",
                "Done ticks the task and moves on.",
                "Pause stops the clock; 5 min adds five minutes.",
                "Skip moves on without the task; End stops the whole Beast Mode.",
                "Over its time, the clock counts up in red with a plus.",
                "Lists hides the clock; the Beast Mode keeps running.",
            ]),
            GuidePart(key: "summary", title: "The end and the log", symbol: "list.bullet.clipboard.fill", tint: Paint.of(5).fill, lines: [
                "You see how many tasks are done, the time, and late or early.",
                "Every task shows its real minutes against the planned ones.",
                "Done closes it; the Log keeps every Beast Mode.",
                "Run again starts the same list once more.",
            ]),
            GuidePart(key: "keys", title: "On the Mac: keys", symbol: "command", tint: Paint.of(6).fill, lines: [
                "⌘N makes a new list; ⌘, opens Settings.",
                "⇧⌘? opens the window with all keys.",
                "In a list: ⌘S saves, Esc cancels.",
                "While running: ↩ Done, P Pause, 5 five more minutes, S Skip.",
                "In the log and in Settings: Esc closes.",
            ], busy: false, macOnly: true),
        ]
        #if os(macOS)
        return parts
        #else
        return parts.filter { !$0.macOnly }
        #endif
    }
}
