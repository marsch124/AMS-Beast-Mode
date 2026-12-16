import Foundation

struct WhatsNewGroup: Identifiable { let title: String; let symbol: String; let lines: [String]; var id: String { title } }
struct WhatsNewVersion: Identifiable { let number: String; let date: String; let groups: [WhatsNewGroup]; var id: String { number } }

/// Every version, newest first.
enum WhatsNewList {
    static let versions: [WhatsNewVersion] = [
        WhatsNewVersion(number: "0.6.4", date: "16 Dec 2026", groups: [
            WhatsNewGroup(title: "Sounds", symbol: "music.note", lines: [
                "New: a short beep after each shout, so you know the voice has finished talking. Before, the voice just stopped.",
                "New: happy tones when the whole list is done: four notes going up. Before, the end was silent.",
                "Settings › Voice has a new switch, Happy tones at the end, on from the start. The beep comes with the shout and is off when the shout is off.",
                "Ending early with End plays no tones.",
            ]),
        ]),
        WhatsNewVersion(number: "0.6.3", date: "16 Dec 2026", groups: [
            WhatsNewGroup(title: "The shout", symbol: "speaker.wave.3.fill", lines: [
                "The voice now says the task's name first, then the quote, such as: Make the bed. Stay hard! Before, it said only the quote.",
            ]),
        ]),
        WhatsNewVersion(number: "0.6.2", date: "16 Dec 2026", groups: [
            WhatsNewGroup(title: "The running screen", symbol: "flame.fill", lines: [
                "The list's name and the task count are now much bigger and centred: the name in 34 points, TASK 1 OF 6 under it in 24. Before, both stood in one small line at the left, in 18 points.",
                "End moved down: it is now the fourth button in the row with Pause, Skip and PARAGON. Before, it was a small word at the top right.",
            ]),
            WhatsNewGroup(title: "Ending a Beast Mode", symbol: "stop.fill", lines: [
                "The End question has no words any more: the app icon and two buttons, End and Continue.",
                "End now takes you straight back to the front page. Before, the summary came first. The Beast Mode is still kept in the log.",
                "Continue, a tap beside the box, or Escape on the Mac goes back to the clock.",
            ]),
        ]),
        WhatsNewVersion(number: "0.6.1", date: "16 Dec 2026", groups: [
            WhatsNewGroup(title: "The running screen", symbol: "flame.fill", lines: [
                "The task's name now stands at the top, right under the row of blocks. Before, it was under the clock.",
                "1 MIN is now a big blue button of its own, right under Done: 70 points high with big letters. Before, it was one of four small buttons, 54 points high.",
                "The row under it now has three buttons: Pause, Skip and PARAGON.",
            ]),
            WhatsNewGroup(title: "Notes to PARAGON", symbol: "tray.and.arrow.down.fill", lines: [
                "Send no longer opens PARAGON: you stay in Beast Mode. The note waits in PARAGON's shared box and lands in its Inbox the next time PARAGON opens.",
                "The list's name and the task are added to the note by themselves, like this: Buy new sponges — Beast Mode: Noon attack · Take out the dishes.",
                "The note page shows what will be added, under the first line.",
            ]),
        ]),
        WhatsNewVersion(number: "0.6", date: "16 Dec 2026", groups: [
            WhatsNewGroup(title: "New: a shout at each task", symbol: "speaker.wave.3.fill", lines: [
                "When a task starts, a voice reads one of seven quotes out loud, such as Who's gonna carry the boat? and Stay hard.",
                "They come in random order: all seven once before any comes again.",
                "Music that is playing gets quieter for a moment, then comes back. When the Beast Mode ends, the voice stops.",
                "Settings has a new switch, Shout at each task, to turn it off. It is on to begin with.",
            ]),
            WhatsNewGroup(title: "The front page", symbol: "list.bullet", lines: [
                "The next start (such as Today 12:00) moved down: it now sits at the bottom, just above the + button. Before, it stood right under the blue Beast Mode panel; now the lists start there.",
            ]),
            WhatsNewGroup(title: "The list page", symbol: "square.and.pencil", lines: [
                "The title at the top now reads EDIT LIST (or NEW LIST) in bold blue, the blue of the app icon. Before, it was a plain black List.",
                "The cross after each task's minutes is gone. To remove a task, tap its minutes and pick Remove task at the bottom.",
                "The line Drag a task by its handle to move it is gone. The three lines still move a task.",
                "Add task is now a big full-width green button, 52 points high. Before, it was a small green line at the right.",
            ]),
            WhatsNewGroup(title: "Opening screen", symbol: "flame.fill", lines: [
                "It now has the colours of the app icon: a blue background where it was black, a gold-and-orange mane and beast, and a gold wristband where it was green.",
            ]),
        ]),
        WhatsNewVersion(number: "0.5", date: "16 Dec 2026", groups: [
            WhatsNewGroup(title: "The running screen", symbol: "flame.fill", lines: [
                "The round ring is gone. Now the time left stands in very big letters, with a row of 24 teeth under it that go dark one by one.",
                "Done is much bigger: 104 points high, where it was 58.",
                "The 5 min button is now 1 min: each press gives the task one more minute. On the Mac the key is 1, where it was 5.",
                "The panel with the next task and the end time is now at the very bottom, in plain grey letters. Before, it stood above Done in bold green.",
                "The Lists button up at the left is gone. The list's name and the task count stand there instead.",
                "The four small buttons now show their symbol above the word.",
            ]),
            WhatsNewGroup(title: "New: a note to PARAGON", symbol: "tray.and.arrow.down.fill", lines: [
                "A new button PARAGON on the running screen: write down a thought and press Send. It goes to PARAGON's Inbox, and the clock runs on.",
                "PARAGON opens to take the note; come back to Beast Mode with the back arrow at the top left of the iPhone.",
                "On the Mac the key is N, and Command Return sends.",
            ]),
            WhatsNewGroup(title: "New: nod twice = Done", symbol: "airpods", lines: [
                "With AirPods on, nod twice and the running task is ticked as done. You hear a short sound.",
                "It listens only while a Beast Mode runs and is not paused. The bottom panel says AirPods on when it listens.",
                "The app asks for Motion the first time. Settings has a switch, Nod twice = Done, to turn it off.",
                "It needs AirPods that sense head movement, such as AirPods Pro, AirPods 3 or later, or AirPods Max.",
            ]),
            WhatsNewGroup(title: "The summary", symbol: "list.bullet.clipboard.fill", lines: [
                "The list's name is now very big, in the list's colour. Before, it was a small line under Beast Mode Done.",
                "Run again is gone. Start the list again from the front page.",
            ]),
        ]),
        WhatsNewVersion(number: "0.4.1", date: "16 Dec 2026", groups: [
            WhatsNewGroup(title: "Opening screen", symbol: "flame.fill", lines: [
                "The opening screen now stays until you tap it. Before, it went away by itself after about two seconds.",
                "It says so under the title: Tap to start on the iPhone, Click to start on the Mac.",
                "On the Mac, Return, Space and Escape also go on.",
            ]),
        ]),
        WhatsNewVersion(number: "0.4", date: "16 Dec 2026", groups: [
            WhatsNewGroup(title: "The front page", symbol: "house.fill", lines: [
                "The BEAST MODE panel at the top is blue, like the app icon. Before, it was rust red.",
                "The start button on each list is a big play sign that fills the whole button. Before, it was a small play sign with the word Start on a dark block.",
                "Settings is the cog alone, without the grey block behind it, and a little bigger.",
                "New list is a round + button at the bottom, in the middle, in line with the cog. Before, it was a wide NEW LIST button under the lists. It hides when you have 7 lists.",
            ]),
        ]),
        WhatsNewVersion(number: "0.3", date: "16 Dec 2026", groups: [
            WhatsNewGroup(title: "The list page", symbol: "square.and.pencil", lines: [
                "The total time of a list stands big at the top right, as only the number, such as 15 min. Before, it read Total 15 min in small letters.",
                "The panel with the list's name takes the colour you pick for the list. Before, it was grey with a rust name.",
            ]),
            WhatsNewGroup(title: "App icon", symbol: "app.fill", lines: [
                "The app icon has more colour: the beast is gold to orange on blue. Before, it was white on rust red.",
            ]),
            WhatsNewGroup(title: "The front page", symbol: "alarm.fill", lines: [
                "The top line shows only the day and time, such as Today 12:00, a bit bigger. Before, it also showed the list's name, in capitals.",
            ]),
        ]),
        WhatsNewVersion(number: "0.2", date: "16 Dec 2026", groups: [
            WhatsNewGroup(title: "Repeat", symbol: "repeat", lines: [
                "New: a list can repeat every month. Pick a date (the 1st to the 31st, or the last day), or a weekday such as the first Monday or the last Friday.",
                "A date the month does not have, such as the 31st in February, falls on the month's last day.",
                "Repeat now has three choices in a row: Never, Weekly and Monthly. Before, you only saw the weekday buttons.",
                "Weekly always shows Every week, 2nd week, 3rd week and 4th week. Before, that row came only after you picked a weekday.",
                "Weekly with no weekday picked is not saved; the page asks for a weekday.",
                "Show in Calendar makes a monthly event for a monthly list.",
            ]),
            WhatsNewGroup(title: "The list page", symbol: "square.and.pencil", lines: [
                "Add task now stands at the right. Before, it stood at the left.",
                "A new task starts at 3 minutes. Before, it was 5.",
                "The start time is set at the right. Before, it was at the left.",
                "The line with Starts and ends is black and stands at the left. Before, it was orange and at the right.",
            ]),
            WhatsNewGroup(title: "The front page", symbol: "alarm.fill", lines: [
                "The top line shows only the list and its time, such as Inbox zero, Today 16:00. Before, it also said Next and how long until then.",
                "The beast mark and BEAST MODE stand in the middle on a rust panel. Before, they stood at the left on the plain page.",
                "The gear for Settings is down at the right corner. Before, it was up at the right.",
                "The Log has moved into Settings, as its first row. Before, it was a button on the front page.",
            ]),
            WhatsNewGroup(title: "Fixed", symbol: "wrench.and.screwdriver.fill", lines: [
                "A tap on the reminder at start time now starts the list also when the app was closed.",
                "An eighth list can no longer slip in from another device or through Undo.",
                "Undo after Remove list makes a new calendar event when the list is in Calendar.",
                "The app says so when a list has Reminders on but reminders are not allowed.",
                "With few lists, reminders are planned further ahead: 30 starts for one list, where it was 4.",
                "On the Mac the list's name is no longer cut in half, and Command N does nothing while a list is open.",
                "Update the iPhone and the Mac together: this version writes a newer file, and the older one then asks for the update.",
            ]),
        ]),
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
