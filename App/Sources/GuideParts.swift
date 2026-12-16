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
    /// Shows the four faces of the beast (`BeastMoodsRow`) in place of a picture.
    var showsBeast = false
    var id: String { key }
    var pictureName: String { "guide-" + key }
}

enum GuideParts {
    static var all: [GuidePart] {
        let parts = [
            GuidePart(key: "lists", title: "Your lists", symbol: "list.number", tint: Look.rust, lines: [
                "You keep up to seven lists, each in its own colour; a lock and Hard marks a hard list.",
                "The next start sits at the bottom, above the + that asks how to make a new list.",
                "Tap a list to change it; press and hold for Open, Duplicate, Send or Archive.",
                "Start runs it at once.",
                "Drag a list to move it.",
                "The gear, down at the right, opens Settings and the Log.",
                "Archived (n), under the lists, opens the archived lists: Bring back, Remove, or Run again on a new day for a one-day list.",
            ]),
            GuidePart(key: "chooser", title: "New list: five ways", symbol: "plus.circle.fill", tint: Look.blue, lines: [
                "Empty list: type the tasks yourself.",
                "Talk it in: say the tasks and their minutes, such as Make the bed, 3 minutes.",
                "From a photo: a handwritten or printed list, one task per line; the picture is not kept.",
                "Ready-made: six starter lists to change.",
                "From PARAGON: tick today's actions to use; PARAGON is only read.",
                "Every way but Empty opens the list page filled in; nothing is saved until Save.",
            ]),
            GuidePart(key: "list", title: "Build a list", symbol: "square.and.pencil", tint: Look.orange, lines: [
                "Give the list a name and pick one of seven colours.",
                "Add up to seven tasks.",
                "Pick the minutes of each task.",
                "Drag the three lines to move a task.",
                "To remove a task, tap its minutes and pick Remove task.",
                "A line under a task, Takes you about 7 min, has a button to use the learned time.",
                "Cancel leaves the list as it was; Save keeps it; Duplicate, Send, Archive and Remove list are at the bottom.",
                "Archive rests a list: off the front page, no reminders, no calendar event, not one of the seven.",
            ]),
            GuidePart(key: "list-2", title: "Time, repeat, reminders, Calendar", symbol: "alarm.fill", tint: Look.moss, lines: [
                "Start time says when the list begins and when it ends.",
                "Repeat: Never (one day), Weekly or Monthly.",
                "Weekly: pick the weekdays, every week or every 2nd, 3rd or 4th week.",
                "Monthly: a date, or a weekday such as the first Monday.",
                "Reminders come 10 minutes before and at the start time.",
                "Show in Calendar keeps one event for the list.",
            ]),
            GuidePart(key: "while", title: "While it runs", symbol: "waveform", tint: Look.blue, lines: [
                "Background sound: Rain, Drums, Ticking clock or Heartbeat; picking one plays 3 seconds.",
                "It plays under your own music and goes quiet while the voice speaks.",
                "Music: a Spotify playlist starts with the list, pauses with it and stops at the end.",
                "To pick it: in Spotify copy the playlist's link, then tap Music and Paste.",
                "On the iPhone, Spotify opens for a moment at the start and brings you back.",
                "Hard mode: no Pause and no Skip; End still works.",
                "While a song shows on the run screen, Next song under it jumps to the next one.",
                "Music off pauses Spotify for the rest of the run; Music on brings it back.",
            ]),
            GuidePart(key: "run", title: "Beast Mode running", symbol: "flame.fill", tint: Look.maroon, lines: [
                "The big time is what is left; the teeth under it go dark.",
                "Done ticks the task and moves on. With AirPods on, nod twice.",
                "1 MIN gives the task one more minute.",
                "End asks once (End or Continue), then goes back to the front page.",
                "PARAGON sends a note with the list and task to PARAGON's Inbox; PARAGON stays closed.",
                "As each task starts, a voice says its name and a shout, then beeps; when the list is done, four happy notes play.",
                "Pause stops the clock and Skip moves on; a hard list has neither.",
                "At the bottom: the next task, when it all ends, and a microphone line when it listens.",
                "Headphones with a song: what the list's Spotify music plays now.",
            ]),
            GuidePart(key: "voice", title: "Talk to the app while it runs", symbol: "mic.fill", tint: Paint.of(1).fill, lines: [
                "Say Beast, done, Beast, skip, Beast, one more minute, Beast, pause or Beast, continue.",
                "The word Beast must come first; a soft low note answers.",
                "The microphone is on only while a list runs, and the words are worked out on the device.",
                "Call-outs: the voice says Halfway and One minute left.",
                "With the screen dark, both work only while a background sound plays.",
            ], busy: false),
            GuidePart(key: "beast", title: "The beast", symbol: "pawprint.fill", tint: Look.orange, lines: [
                "It pops up top right for about 2 seconds, and taps go through it.",
                "NICE. after the 1st, 4th, 7th Done; STILL THERE? after a 2-minute pause.",
                "BEAST! when the list is done; LET'S GO. once a day when the app opens.",
                "Settings has a switch to turn it off.",
            ], busy: false, showsBeast: true),
            GuidePart(key: "summary", title: "The end and the log", symbol: "list.bullet.clipboard.fill", tint: Paint.of(5).fill, lines: [
                "You see how many tasks are done, the time, and late or early.",
                "Every task shows its real minutes against the planned ones.",
                "Done closes it; the Log in Settings keeps every Beast Mode.",
                "A list set for one day moves to Archived when run to its end; Undo on the summary brings it back.",
                "A lock and HARD MODE shows a hard run.",
            ]),
            GuidePart(key: "proof", title: "The proof photo", symbol: "camera.fill", tint: Paint.of(5).fill, lines: [
                "ADD PROOF PHOTO on the summary takes a picture (on the Mac: ADD PROOF PICTURE).",
                "It shows on the summary and in the log; tap it to see it big.",
                "Retake or Remove photo changes your mind.",
                "A camera and Photo mark the log row.",
                "It stays in your iCloud folder, not in the safety copies.",
            ]),
            GuidePart(key: "send", title: "Sending a list", symbol: "paperplane.fill", tint: Look.rust, lines: [
                "Send is at the bottom of a saved list, or press and hold it on the front page.",
                "SEND AS PICTURE sends the card; SEND AS TEXT sends plain words.",
                "SEND FOR BEAST MODE sends a small file a friend with Beast Mode can open.",
                "A list you receive opens on the list page and is never saved by itself.",
            ]),
            GuidePart(key: "shouts", title: "Your shouts and the volumes", symbol: "speaker.wave.3.fill", tint: Look.ochre, lines: [
                "Settings › Voice › Your shouts: add, change or remove what the voice shouts, up to 30.",
                "Hear says one out loud; Take the first seven back brings the original ones.",
                "With no shouts left, only the task's name is said.",
                "Volume: three sliders, Voice, Tones and Background sound, with their figure.",
                "Switches: Call-outs, Voice commands and The beast pops up.",
            ]),
            GuidePart(key: "siri", title: "Siri and the Action button", symbol: "sparkles", tint: Paint.of(6).fill, lines: [
                "Say Start Morning attack in Beast Mode, with any list's name.",
                "Shortcuts has the action Start a list.",
                "iPhone Action button: Settings › Action Button › Shortcut › Beast Mode › Start a list.",
            ], busy: false),
            GuidePart(key: "keys", title: "On the Mac: keys", symbol: "command", tint: Paint.of(6).fill, lines: [
                "⌘N makes a new empty list; ⌘, opens Settings.",
                "⇧⌘? opens the window with all keys.",
                "In a list: ⌘S saves, Esc cancels.",
                "While running: ↩ Done, P Pause, 1 one more minute, S Skip, N note to PARAGON, M next song, O music off or on.",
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
