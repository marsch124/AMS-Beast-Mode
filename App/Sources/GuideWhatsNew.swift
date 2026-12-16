import Foundation

struct WhatsNewGroup: Identifiable { let title: String; let symbol: String; let lines: [String]; var id: String { title } }
struct WhatsNewVersion: Identifiable { let number: String; let date: String; let groups: [WhatsNewGroup]; var id: String { number } }

/// Every version, newest first.
enum WhatsNewList {
    static let versions: [WhatsNewVersion] = [
        WhatsNewVersion(number: "0.1", date: "16 Dec 2026", groups: [
            WhatsNewGroup(title: "Lists and tasks", symbol: "list.number", lines: [
                "You keep up to 7 lists. Each has a name and one of seven colours: Rust, Orange, Moss, Ochre, Maroon, Storm and Plum.",
                "Each list holds up to 7 tasks. A task has a name and its own minutes: 1 to 10, 12, 15, 20, 25, 30, 40, 45, 50, 60, 75, 90 or 120.",
                "The total minutes of the list show while you build it.",
                "Save tidies the list: it takes blanks off the ends of names and drops tasks without a name. A list needs a name and at least one task.",
                "Drag the three lines to move a task. The cross takes a task off the list.",
                "Drag a list on the front page to move it among the others.",
                "Duplicate makes a copy named with a 2 after it. The copy has the same tasks and is not in Calendar.",
                "Remove list asks first. The Beast Modes you already ran stay in the log.",
            ]),
            WhatsNewGroup(title: "Time and repeat", symbol: "alarm.fill", lines: [
                "A list can have a start time, set to 07:00 when you switch it on. The editor shows when it starts and when it ends.",
                "Repeat on the weekdays you pick, every week or every 2nd, 3rd or 4th week. The counting starts from the week you first saved the list as repeating.",
                "Or pick one day. With no day picked, it is today, or tomorrow when the time has already passed.",
                "The front page shows the next start of all your lists, with the day, the time and how long it is until then.",
            ]),
            WhatsNewGroup(title: "Reminders and Calendar", symbol: "bell.fill", lines: [
                "Each list can remind you 10 minutes before it starts and at its start time. A switch per list turns this on and off.",
                "The app asks once to send reminders, the first time you save a list with reminders and a start time. Settings has a button to ask again.",
                "The switch Show in Calendar puts one event for the list in Apple Calendar, with its tasks in the notes, and keeps it in step when you save the list. A repeating list gets a repeating event.",
                "Remove the list, or switch the Calendar off, and the event goes. If Calendar does not allow it, the app says so.",
            ]),
            WhatsNewGroup(title: "Running a Beast Mode", symbol: "flame.fill", lines: [
                "Start runs a list in one go: one task at a time, a big clock inside a ring of teeth, and a row of blocks, one per task.",
                "Under the clock: the next task, and when the Beast Mode ends as things stand, on time, late or early.",
                "Done ticks the task and moves on. Pause and Resume stop and start the clock. 5 min gives the task five more minutes. Skip moves on. End stops the Beast Mode; the tasks left count as skipped.",
                "When a task's time is up, an alarm sounds. Then the clock counts up in red with a plus, until you tick the task.",
                "The Lists button hides the clock and the Beast Mode goes on. A card on the front page takes you back to it.",
                "On the iPhone the clock also shows on the Lock Screen.",
                "The clock is worked out from real moments, so it is right after the screen went dark or the app was closed.",
                "On the Mac: Return is Done, P is Pause, 5 is five more minutes, S is Skip.",
            ]),
            WhatsNewGroup(title: "The end and the log", symbol: "list.bullet.clipboard.fill", lines: [
                "When the last task is through, a summary shows the tasks done, the time, and late or early.",
                "Every task shows its real minutes against the planned minutes, or Skipped.",
                "Run again starts the same list once more. Done closes the summary.",
                "The log keeps every finished Beast Mode, newest first. Open one for its tasks; Remove from log takes it out.",
            ]),
            WhatsNewGroup(title: "iCloud and safety copies", symbol: "icloud.fill", lines: [
                "Your lists and your log are saved in iCloud and shared between your iPhone and your Mac. Two devices that change something at the same moment are joined without losing either.",
                "Each device also keeps its own full copy. A file that cannot be read is never written over.",
                "A safety copy is made every day, and 60 daily copies are kept. Each copy is read back before it counts.",
                "Settings: Make a copy, Prove a copy (written, read back and compared), and Put back from this copy. Before anything is put back, a copy of the lists as they are now is kept.",
                "Every change is also written to a log file, with what it was before.",
            ]),
            WhatsNewGroup(title: "Look and the Mac", symbol: "paintpalette.fill", lines: [
                "A wild opening screen: a fur mane drops in, the horns rise, the beast stomps and three claws cut across. A tap ends it at once.",
                "Earth colours by day and by night, big heavy letters and full-colour buttons.",
                "One app for iPhone and Mac. On the Mac: New list with Command N, Settings with Command comma, the window with all keys with Shift Command question mark.",
                "How it works and What's new are in Settings.",
            ]),
        ]),
    ]
}
