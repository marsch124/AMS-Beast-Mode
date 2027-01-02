# AMS Beast Mode - specification (version 0.1, build 1, 16 Dec 2026)

Platforms: iPhone (iOS 26) and Mac (macOS 26), ONE target, SwiftUI, Swift 5 mode. Built with XcodeGen (`project.yml`, scheme `AMSBeastMode`).
Rules live in the Swift package `Core/Sources/BeastCore` (no screens; `swift test --package-path Core`). Screens live in `App/Sources`. Colours and the Lock Screen types live in `Shared/`. The Lock Screen clock is the target `AMSBeastModeWidgets` (iPhone only, `Widget/`). The AMSKeys package (pinned to one commit in `project.yml`) supplies the All keys window.
Every example name in the app, the tests and the pictures is invented. Nothing real is in this repository.

## 1. What the app is

The owner builds up to 7 lists. A list holds up to 7 timed tasks. A list is run in one go as "a Beast Mode": one task at a time, ticked off against a clock. A list has a start time, can repeat on chosen weekdays every 1 to 4 weeks, has its own reminders (10 minutes before and at the start), and has a switch "Show in Calendar". A log keeps every finished Beast Mode.

Limits (`Limits`, `Model.swift`): lists 7, tasks per list 7, minutes per task at most 240 (the picker offers up to 120), "every N weeks" at most 4.

## 2. Look

- Earth colours of a barbarian toy, matte, no glow, no teal. Day and night looks (`Color(day:night:)`). Icons are SF Symbols; the app mark is drawn (`BeastMark`) and the app icon is hand-drawn (0.3: a gold-to-orange beast on blue).
- Compact: 8 pt at the page and card edges, 4 to 6 pt between things. Apple text styles, heavy compressed letters (`Look.heavy`) for titles and the clock.
- Buttons are full colour on a darker edge (`SlabButton`); pressing pushes the block down onto the edge. Never grey. On the Mac a button shows its key inside itself (`KeyHint`).
- Every page where something is changed has Cancel and Save (or Done); Escape is Cancel on the Mac.
- Wild opening screen (`Splash`): a fur mane drops in, the horns rise, the beast stomps, three claws cut across; the moves take about 1.5 seconds; since 0.4.1 it then STAYS until a tap or click (Mac also Return, Space, Escape), with the words "TAP TO START" / "CLICK TO START" under AMS; a tap during the moves also goes on; reduced motion is respected. Not shown in test runs unless `-splash`. Colours since 0.6, from the app icon: background a gradient 30537E→22405F; mane F6C23A→F07A2A over C4561A; spike ring F07A2A; navy 172C44 circle behind the beast; the beast mark F6C23A→F07A2A; title ivory with a navy shadow; claw cuts 29496F; "AMS" gold; wristband F6C23A with C77A1E edge.

### 2.1 Colours (`Shared/Paint.swift`)

The seven list colours (`Paint.all`; id, name, fill by day / by night, words on it by day / by night). The darker edge ("deep") is every colour channel times 0.62.

| id | Name | Fill day | Fill night | Words day | Words night |
|---|---|---|---|---|---|
| 0 | Rust | A8321E | C8452F | F6EFDC | F6EFDC |
| 1 | Orange | D0621F | E8782E | 1A120C | 1A120C |
| 2 | Moss | 4F6B2C | 8DA85A | F6EFDC | 1A120C |
| 3 | Ochre | C2952A | D9A92F | 1A120C | 1A120C |
| 4 | Maroon | 6E1B1B | 9C3535 | F6EFDC | F6EFDC |
| 5 | Storm | 34507E | 6F8FC4 | F6EFDC | 1A120C |
| 6 | Plum | 6B3A6E | A974AD | F6EFDC | 1A120C |

The other colours (`Look`; day / night):

| Name | Day | Night | Used for |
|---|---|---|---|
| page | FFFFFF | 121214 | the page: white by day, dark grey by night (owner, 16 Dec 2026: no brownish backgrounds) |
| card | F0F0F3 | 232326 | a card |
| field | E1E1E6 | 34343A | a field inside a card |
| text | 111113 | FFFFFF | words |
| soft | 4A4A50 | C8C8CE | quiet words |
| rust | A8321E | E0604A | titles, Cancel, Save |
| orange | D0621F | E8782E | the Tasks heading, start time |
| moss | 4F6B2C | 8DA85A | done, repeat, "Add task" |
| ochre | A67C12 | D9A92F | reminders, next start |
| maroon | 6E1B1B | A63A3A | cross, remove, End |
| fur | 5C5C62 | 5C5C62 | drag grip, gear, dim blocks (at 45 percent) |
| ivory | F6EFDC | F6EFDC | words on dark blocks |
| soot | 1A120C | 1A120C | words on light blocks |
| over | B3261E | FF6B5A | over its time (one signal colour) |

The colour of a list means nothing. The tasks' number squares in the editor use the seven colours in turn (task 1 Rust, task 2 Orange, and so on), also meaning nothing.
The splash has its own colours: charcoal 161618, fur C4561A, deep fur 8A3F1C, band A9B878, deep band 5E7036.

### 2.2 Signs (what the marks mean; shown in How it works, "Signs in this app")

- The ring of teeth around the clock: time left on the task. The teeth go dark one by one as time runs out. Over its time the whole ring is red.
- Red clock with a plus ("+02:15", the words "OVER TIME"): the task is over its time. `Look.over` is also used for the editor's problem line, the real time in the summary when it is longer than planned, and the block of the task that is over its time (see section 16).
- The row of blocks above the clock: one block per task. Moss: done. Plum: skipped. Orange: the task that is on. Dim grey: still to come. Red: the task that is on is over its time.
- Tick on moss green: done. Forward arrow on plum: skipped.
- Bin (in the minutes menu and the press-and-hold menu of a task, since 0.6; the cross is gone): takes a task off the list. Three lines: drag to move (tasks and lists).
- Bell: the list reminds you ("Reminders" on the list card, only with a start time). Calendar mark: the list is in Apple Calendar ("In Calendar"). Alarm: a start time (editor) and the next start (front page).
- Play with "Start": starts the list. Flame: a Beast Mode is running ("RUNNING NOW" card), the START BEAST MODE button, the empty log.
- Tortoise tile: finished later than planned. Hare tile: finished quicker.
- The list colours: yours to pick.

## 3. Screens

### 3.1 The front page (`ListsPage`)

Top row: the mark and "BEAST MODE"; the button "Log" (opens the log); the gear (opens Settings). A card "RUNNING NOW" (list name, "task n of m", "Back to it") shows while a Beast Mode is running. A card "NEXT" shows the soonest next start of all lists: "Today 07:00" (0.2: without the word NEXT and without the wait; 0.3: without the name, not in capitals, headline size) (0.6: moved down to the bottom bar, just above the round + and the cog, so the lists start right under the header; refreshed every 30 seconds; the day word is Today, Tomorrow, a weekday within 7 days, else "Fri 8 Jan"; the wait reads "now", "in n min", "in n h", "in n days").
The lists stand in a grid (cards at least 300 pt wide), in the owner's order. A list card is a full-colour block with a toothed edge, the name in capitals, the line "6 tasks · 45 min · Mon Wed Fri 07:00" (see 4.3), a bell with "Reminders" (when reminders are on and a start time is set), a calendar with "In Calendar" (when the Calendar switch is on). A tap opens the list editor; the play button "Start" runs it. A list is picked up and dropped on another to move it (`store.reorder`); only lists that moved are stamped.
Empty: the card "Build your first list". Below: "n of 7 lists" and the button NEW LIST. At 7 lists the text reads "7 of 7 lists. Remove one to add another." and the button is gone; New list (also Command N) then says the same in a message.
A new list gets the first colour no other list uses (else Rust) and one empty task.

### 3.2 The list editor (`ListEditor`)

Top: Cancel (Esc), the title ("New list" or "List"), Save (Command S). Cancel drops all changes. Mac window 480 by 700.
- Name (large, heavy letters) and the seven colours; a tick marks the chosen one.
- Tasks: a row per task: drag grip, number square (colour in turn), name field (Return goes to the next task's name), minutes menu (a coloured block "5 min"; at its bottom "Remove task" with a bin, since 0.6 — the cross after the minutes is gone; pressing and holding a row (right-click on the Mac) also offers "Remove task"). The minute choices are 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 15, 20, 25, 30, 40, 45, 50, 60, 75, 90, 120. "n min" (0.3: without "Total", heavy 26 pt) shows at the top right. The name panel takes the list's colour (0.3); its name and the swatch rims use that colour's ink. "ADD TASK · N OF 7" (since 0.6 a full-width moss `SlabButton`, 22 pt letters, 52 pt high; before a small moss line at the right) adds a task and puts the cursor in it; at 7 tasks it reads "7 of 7 tasks. A Beast Mode is short on purpose." (The hint "Drag a task by its handle to move it." was taken away in 0.6.) The page title is "EDIT LIST" / "NEW LIST", headline heavy, in `Look.blue` (30537E by day, 7FA6D6 by night), since 0.6.
- Time card: switch "Start time" (switching on sets 07:00; switching off also switches the Calendar off), a time picker and "Starts 07:00 · ends 07:45" (end = start plus the total minutes, past midnight wraps). "Repeat on": seven day buttons Mon to Sun (moss when on) and the words "Mon Wed Fri" / "Every day" / "Every 2nd week · Mon" / "Does not repeat". With at least one day: a choice "Every week", "2nd week", "3rd week", "4th week". With no day and a start time: "On one day" with a date picker.
- Switches card: "Reminders" ("Needs a start time." without one; else "10 minutes before, and at start time."; on by default for a new list) and "Show in Calendar" ("One event for this list, kept in step. Off = only the app reminds you."). Switching Show in Calendar on sets 07:00 when there is no start time.
- A red line when Save cannot go on: "Give the list a name." / "Add at least one task with a name."
- START BEAST MODE (Rust): saves the list as Save does, closes, starts it.
- Only for an existing list: Duplicate and Remove list.

### 3.3 What Save tidies (`ListEditor.save`)

1. The name and every task name lose blanks at both ends. A task with no name is dropped. Minutes are held between 1 and 240. At most 7 tasks are kept.
2. A list needs a name and at least one task, else nothing is saved.
3. "Every N weeks" is held between 1 and 4.
4. Repeating list (at least one weekday): if it has no week anchor, the anchor becomes today's date (see 4.2); the one day is cleared.
5. Not repeating: every N weeks = 1, the anchor is cleared. With a start time and no day picked: the day is today, or tomorrow when today's start time has already passed.
6. No start time: the Calendar switch is switched off and the day cleared.
7. The list is stored (`store.save`: a new list goes last). If reminders are on and there is a start time, the app asks for permission to send reminders (the system asks only once) and plans the reminders again. Then the calendar event is brought in step (section 8).
Remove list asks "Remove <name>?" ("The list and its reminders go. Beast Modes you already ran stay in the log."), then removes the list (a tombstone, see 12.5) and its calendar event.
Duplicate (needs fewer than 7 lists, else "7 of 7 lists. Remove one to add another."): saves the draft first, then stores a copy with a new identity, the name plus " 2", new task identities, the Calendar switch off and no event; says "Duplicated as <name> 2." and closes.

## 4. Time, repeat and the next start (`Schedule`)

### 4.1 Days

Weeks start on Monday; the clock is the device's own time zone; the calendar is Gregorian with the English (UK) locale. Weekdays are numbered 1 = Monday to 7 = Sunday. Days are written "yyyy-MM-dd". A start time is minutes after midnight (420 = 07:00).

### 4.2 Is a list on, on a day (`Schedule.isOn`)

- Not repeating: on only on its one day.
- Repeating: on when the weekday is among its days and, for "every N weeks" above 1, the number of whole weeks between the Monday of the anchor week and the Monday of that week is zero or more and divisible by N. A missing anchor counts as on.
- The anchor is the day the list was first saved as a repeating list (set at Save, kept on later saves while it stays repeating; cleared when it stops repeating). So "every 2nd week" is counted from the week the list was saved.

### 4.3 Next start and the list line

- Next start (`nextStart`): none without a start time or when removed. A one-day list: its day and time if that is still ahead, else none. A repeating list: the first day from today on (looking up to 7 x 4 + 7 days) on which the list is on and whose start time is after now.
- The line under the name: "n task(s) · m min" and then, with a start time: repeating: "<repeat words> <07:00>"; one day: "8 Jan 07:00"; a start time with no day: "07:00, no day set"; without a start time: "no time set".

### 4.4 The one-day rule

A list that does not repeat and has a start time but no day gets, at Save: today, or tomorrow when the time has already passed.

## 5. Reminders (`Reminders`)

- Which: per list with reminders on, a start time and not removed: 10 minutes before each start ("<name> in 10 minutes", "n task(s) · m min") and at each start ("Beast Mode: <name>", "Tap to start."). A nameless list is called "List". The "10 minutes before" one is left out when that moment has already passed.
- How many ahead: the next 4 starts of each list; at most 60 waiting in all (the system keeps 64); the soonest first. The alarm of the running task counts among the 60 and goes first.
- Sound, time-sensitive, no badge; a reminder that arrives while the app is open still shows as a banner with sound.
- When re-planned: everything that waits is taken away and planned anew (so nothing is doubled) whenever the lists or the log change for any reason (here, another device, a restore), when the app becomes active, when a Beast Mode starts, pauses, resumes, gets more time, moves on or ends, and after Save.
- The "Time is up" alarm: when the task that is on runs out of time ("Time is up", "<task> — tick it when it is done."). It is planned while the clock runs and not while it is paused.
- A tap on a list reminder opens that list's editor; a tap on the "Time is up" alarm brings the running clock up.
- Settings has the state (allowed, off, not asked) and the button "Allow reminders", which asks and then says the result in a message.
- Test runs (`-uiTesting`) never ask and never plan.

## 6. Running a Beast Mode (`RunView`, `RunCenter`, `ActiveRun`)

- One Beast Mode runs at a time. Starting another says "<name> is still running." and brings the clock up. A list with no tasks says "Add a task first."
- The clock is worked out from real moments (the task's start moment, the pause moment), never from a ticking counter, so it is right after the screen went dark or the app was closed. The running state is stored on this device (not in iCloud) after every change and is back, with the clock on screen, when the app starts again.
- Screen: top row "Lists" (hides the clock; the Beast Mode goes on) and "End"; "<list> · TASK n OF m"; the row of blocks; the ring of teeth with "LEFT", the time left (mm:ss, h:mm:ss over an hour) and "of n min"; the task's name; a card with "Next: <task> · n min" (or "Last task") and "Ends 07:42 · 3 min late / 2 min early / on time" (the end as things stand against the plan, in whole minutes); the buttons.
- DONE (Return): ticks the task. Its real time is the time it was on. Moves to the next task.
- PAUSE / RESUME (P): stops the clock ("PAUSED", the time dimmed); resuming moves the task's start later by the pause.
- 5 MIN (5): the task's planned time grows by 5 minutes (the log keeps the new planned time).
- SKIP (S): the task counts as skipped with 0 real seconds; moves on.
- End: asks "End this Beast Mode now?" ("The tasks that are left count as skipped. What you did is kept in the log."), buttons "End now" and "Keep going". The task that is on and all after it count as skipped.
- Over its time (time left below zero): the ring turns fully red, the words "OVER TIME", the clock counts up with a plus ("+00:42"), a buzz on the iPhone. The "Time is up" alarm has sounded at the moment the time ran out. Nothing ends by itself: the clock counts on until Done, Skip or End.
- Shout (`Shout`, `QuoteBag`, 0.6): when a task starts (the first at Start, the next after Done or Skip) a voice (en-US, pitch 0.85) says the task's name and then one of seven quotes (since 0.6.3; `QuoteBag.spoken`: "Make the bed. Stay hard!" — a full stop is added after the name unless it ends in . ! ?; no name = only the quote): "Who's gonna carry the boat?", "Who's gonna carry the broom?", "Move! Are you a punk ass bitch?", "They don't know me.", "Stay hard, mother fucker!", "You're only at 40% of your limit.", "I don't stop when I'm tired. I stop when I'm done." Drawn from a shuffled bag: all seven once before any repeats, and a new bag never opens with the one just heard (rule test). A shout cuts off one still speaking; the end of a Beast Mode (last task, or End) stops it. iPhone: audio session playback / voice prompt, ducks other sound; after speaking or being cut off the session is let go (other apps told, tried again after 0.4 s if busy) and set back to ambient. Pressing and holding a task row (right-click on the Mac) also offers "Remove task", but a press inside the name field may select text instead — the minutes menu is the sure way. Settings › Voice switch "Shout at each task" (`shoutQuotes`, on by default). Never in test runs.
- Sounds (`Tones`, 0.6.4): made in code as 16-bit mono WAV (44.1 kHz, each note fades 10 ms in and out, no sound files). Beep: one note, 1318.5 Hz (E6), 0.12 s, volume 0.35 — played only when a shout finishes by itself (not when cut off), so it belongs to the "Shout at each task" switch. Happy tones: C5 523.25 · E5 659.25 · G5 783.99 for 0.13 s each, then C6 1046.5 for 0.45 s, volume 0.45 — played when the last task is Done or Skipped (not after End); Settings › Voice switch "Happy tones at the end" (`happyTones`, on by default). Both duck other sound like the shout; the sound is let go only after both voice and tone are done. A new shout stops a beep still playing. Rule test: the happy notes rise and the WAV has the right length; the beep stays under 0.3 s. Never in test runs.
- After the last task: the Beast Mode is stored in the log and the summary shows.
- iPhone Lock Screen (`LockScreenClock`, `Widget/BeastWidgets.swift`, a Live Activity with the Dynamic Island): the list colour, the task, its clock, "TASK n OF m", and the next task. Brought up to date after every change, taken away when the Beast Mode ends. It does nothing on the Mac and in test runs, and may stay silent when the owner switched Live Activities off; the clock in the app is the real thing.

## 7. The end and the log (`SummaryView`, `HistoryView`)

- Summary: "BEAST MODE DONE" and the list name; three tiles (Done "3 of 6", Time = the sum of real minutes, and Late / Early / On time with the difference in whole minutes between real and planned); every task with a tick on moss or a forward arrow on plum, its name and "5 min of 5 min" (real of planned; seconds are shown as "m:ss" under 10 minutes when not whole) or "Skipped". A real time above the planned time reads red. Buttons: DONE (Return) and RUN AGAIN (only while the list still exists).
- Log (button "Log" on the front page; Esc or Done closes; Mac window 480 by 640): every finished Beast Mode, newest first: "EEE d MMM · HH:mm · n of m done · k min". A tap opens the same facts and the button "Remove from log". Empty: "Your finished Beast Modes land here."
- A record keeps the list's name and colour at the time, the start and end, and per task the name, the planned seconds, the real seconds and done or skipped.

## 8. Calendar (`CalendarSync`)

- The switch "Show in Calendar" is per list. The app keeps ONE event for the list.
- Title: "Beast Mode: <name>" ("Beast Mode: List" without a name). Not an all-day event. Length: the total minutes of the list (at least 1). Notes: one line per task, "1. Make the bed — 3 min". No alarm (the app has its own reminders).
- Start: for a repeating list its next start; for a one-day list its day and time, also when that has passed.
- Repeat: weekly, every N weeks (1 to 4), on the chosen weekdays, no end.
- Written into the calendar the system names as default for new events. The app asks for full calendar access the first time (text in the app's Info: "Beast Mode puts a list in your calendar when you switch on "Show in Calendar" for it, and keeps that one event in step when you change the list.").
- The event is found again through the calendar's own external identifier, kept in the list (`calendarEventID`, synced like the rest), so any device finds the same event. The device where the list is saved writes the event (every save updates it with the future events of the row); the other devices do not write events by themselves.
- Off, removed list, or a list that lost its start time: the event is taken away (when it is already gone, nothing happens). When the calendar says no, the app says so in a message and keeps the identifier for a later try. Messages: "Calendar access is off. Allow it in Settings › Privacy › Calendars.", "No calendar to put the event in. Pick a default calendar in Settings › Calendar.", "The calendar event was not saved: ...", "The calendar event was not removed: ...". On success: "<name> is in your calendar."
- Test runs use a stand-in and never touch the calendar.

## 9. Settings (`SettingsView`)

A sheet from the gear (Command comma on the Mac), a Done button (Esc). Cards:
- Help: How it works (sheet), What's new (sheet), All keys (Mac only; closes Settings, then opens the All keys window).
- Reminders: whether reminders are allowed; the button "Allow reminders" (asks, then says "Reminders are allowed." or "Reminders are not allowed. You can allow them in the system settings, under Notifications.").
- iCloud: Kept in ("iCloud" or "This device"), State (Not saved: ...; Looking for your lists in iCloud; Waiting for iCloud; The shared file could not be read; else iCloud's own word: Up to date, Uploading…, Downloading…, Waiting to upload, A newer version is waiting in iCloud, The upload/download failed, Not in iCloud — turn on iCloud Drive for the app on every device), Last synced, "Joined from two devices" (count, when above zero), the storage notice when something is wrong, and the button Sync now.
- Safety copies: the last proof date; the buttons Make a copy and Prove a copy (both say the result in a message); the list of copies (eight, or all), each with its kind, when, what it holds ("4 lists, 2 Beast Modes") and "Put back from this copy" (asks first).
- About: "Version 0.1 (1)", read from the app's bundle.

## 10. How it works and What's new

- How it works: parts 1 Your lists (`guide-lists`), 2 Build a list (`guide-list`), 3 Time, repeat, reminders, Calendar (`guide-list-2`), 4 Beast Mode running (`guide-run`), 5 The end and the log (`guide-summary`), 6 On the Mac: keys (text only, Mac only), then "Signs in this app". A part is one picture (a day and a night version of the asset) and a few lines of one short sentence each. The picture shows only when its asset exists. A tap shows it bigger. In a busy picture the lines carry numbers that match numbered circles; the circle places are the one table `GuideCircles.table` at the top of `GuidePictures.swift` (picture name to a list of number, x 0 to 1, y 0 to 1). Parts 1 to 5 are numbered once their picture is there.
- What's new: every version, newest first, in plain words (`GuideWhatsNew.swift`). Every release adds its entry, updates How it works and this specification.

## 11. Keys (Mac)

Command N New list; Command comma Settings; Shift Command ? All keys (the window opens through the notification `showKeys`; a key catcher takes the key ahead of the Help menu). In a list: Command S Save, Esc Cancel. In a running Beast Mode: Return Done, P Pause or resume, 5 five more minutes, S Skip. In the summary: Return Done. In the log, Settings, How it works and What's new: Esc closes. The All keys window (`AllKeys.swift`) lists these; the keys are fixed, so it has no Settings button.

## 12. The data file and its safety rules (`Store`, `AppData`, `DataGuard`)

### 12.1 Where

- One file `beastmode.json` in the app's iCloud folder (container `iCloud.com.schabbauer.AMSBeastMode`, inside its `Data` folder). Without iCloud: the app's own folder `AMSBeastMode` in Application Support ("This device").
- This device's own full copy `beastmode-local.json` in `Application Support/AMSBeastMode`, outside iCloud, written at every save and read first at every start.
- Beside the file: the folder `Safety copies` and the folder `Log`.
- Format 1 (`AppData.currentFormat`). Raised by one whenever a stored field is added.

### 12.2 What is in the file

`format`, `savedAt`, `settings` (modifiedAt, lastRestoreProofAt), `lists` and `runs`. A list: id, name, paint 0 to 6, tasks (id, name, minutes), startMinute, day, weekdays, everyWeeks, weekAnchor, inCalendar, calendarEventID, reminders, order, changedAt, removedAt. A finished Beast Mode: id, listID, listName, paint, startedAt, endedAt, results (name, plannedSeconds, actualSeconds, outcome done or skipped), changedAt, removedAt. Moments are written with whole milliseconds. A missing field gets its default (reminders on, every 1 week, and so on).

### 12.3 Saving

- A change is written 0.4 seconds later; at once when the app leaves the front; "Sync now" and every return to the app first fetch what another device wrote and join it in.
- Before each write the file on disk is read and joined with this device's data (newest change per record wins by `changedAt`; a removal is a change; the very same moment is settled the same way on every device: a removal wins, else the text that sorts last). Nothing either side holds is dropped. The write is atomic.
- Nothing is ever written: over a file that exists but could not be read (it is parked as "Could not be read <fingerprint>.json" in Safety copies, once per content, and a banner asks the owner what to do); when the data holds nothing at all; before the shared file has been read or is known not to exist (until then saves go to this device only and "Changes are waiting to reach iCloud" shows); when a newer version of the app saved the file (format higher than this app's; a banner asks to update, no change is accepted).
- A record this version cannot read stays in the file exactly as it was ("n entries in the file could not be read..."), and the file as a whole counts as damaged only when an entry cannot even be kept.
- Another device's save shows up by itself (a file watcher). Two devices that write at the same moment: iCloud's set-aside copies are joined in (count shown in Settings). A new empty device waits for iCloud's answer and never decides "there is no file" by a timer; the owner can say "There are no lists from before — start here". A device last used with another Apple account sets its old local copy aside ("From another iCloud account ...") and says so.
- A file written while iCloud was off, once joined into the shared file, is kept as the copy "Saved without iCloud <moment>".

### 12.4 Safety copies

- One "Daily <yyyy-MM-dd>.json" after the first successful save of the day (not when there is nothing). The last 60 daily copies are kept; named copies are all kept.
- Kinds: Daily copy; Copy made by hand (Make a copy); Proof copy; Kept before putting back ("Before putting back"); Saved without iCloud; File that could not be read.
- Every copy is read back and counted against the data before it counts; a copy that fails is removed.
- Prove a copy: a fresh copy is written, read back byte for byte, decoded and counted; on success the date is stored in the settings (shown in Settings).
- Put back: first a copy of now is kept ("Before putting back"); then the data is exactly as in the copy. Each restored record is stamped "now", so it holds on every device; what exists now but not in the copy is removed with a tombstone (counted and said in a message) and stays in the kept copy and in the log. Nothing is erased for good.

### 12.5 Removing

A removed list or log entry stays as a tombstone with `removedAt`, so other devices learn of it and an old device cannot bring it back. After 30 days its content is blanked (name, tasks and so on); the empty tombstone stays for good. Undo hands a record back without `removedAt`.

### 12.6 The change log

Every change of a list or of the log is written, with the record before and after as text, to `Log/<device> <id> <yyyy-MM>.jsonl` (one file per device and month, so two devices never write the same file; lines are only ever added; lines that could not be written wait for the next write). Reading is newest first. Test runs write none.

### 12.7 Device-only choices

The running Beast Mode (`activeRun`), the device id and the Apple account mark are in this device's settings, never in iCloud.

## 13. Launch arguments (tests and pictures)

`-uiTesting`: a throwaway folder and its own settings suite `AMSBeastMode-UITest` (emptied at every start); never the real lists; no splash; no reminders, calendar or Lock Screen. With it: `-sample` (the invented lists and two finished Beast Modes of "Morning attack"), `-needsUpdate`, `-saveProblem`, `-waitingForCloud`, `-running` (the first list, in its third task, 2 min 18 s in), `-splash` (shows the splash and holds it), `-open:<key>` and `-show:<key>` (read by `RunMode.openKey` and `showKey`; no screen reads them yet), `-windowSize:WxH` (Mac, sets the window size). `-storeDrill:<file>` (debug build only): runs the real saving code against real files in a throwaway folder, writes PASS or FAIL per check, quits before a window opens (`Tools/store-drill.sh`). The colon form is for the Mac, where a bare word after a flag can arrive as a file to open.

## 14. Tests

`Core/Tests/BeastCoreTests`: `RulesTests` (days, repeat, next start, summaries) and `StoreRulesTests` (merging, unreadable records, restore, tombstones). Run: `swift test --package-path Core`. GitHub runs them on every push (`.github/workflows/tests.yml`).

## 15. Limits of this version

No widget other than the Lock Screen clock. Import only of a `.beastlist` list file (0.7, section 0.7 below). The Lock Screen clock is for the iPhone only. A reminder's sound comes from the system alarm; with reminders not allowed there is no sound when a task's time is up.

## 16. One colour, one meaning

- Red (`Look.over`) means only "over its time": the running clock, the block of the task that is on, and a real time above the planned time in the summary and the log. A missing name or task in the editor is written in maroon.
- Plum (`Look.skipped`, B 6B3A6E by day, A974AD by night) means "skipped" in the Beast Mode itself (blocks, results) and nothing else. The tick circle of the PARAGON picker (0.7) is Storm blue (`Paint.of(5)`): "chosen for the new list".
- A tap on the reminder at start time ("Tap to start.") starts that list at once; if another Beast Mode is running, that one is shown. A tap on "in 10 minutes" opens the list.
- A task takes at most 120 minutes (the longest choice in the editor; `Limits.maxMinutes`).

### Added after the second review (16 Dec 2026)
- 7 lists is a rule of the store itself (`Store.save`): a new list, a duplicate or an Undo of a removal is refused with "7 of 7 lists. Remove one to add another." when 7 are there, also when another device added one meanwhile.
- Reminders are planned further ahead the fewer lists remind: 60 divided by twice the number of reminding lists, at least 4 starts each (1 list: 30 starts, 7 lists: 4).
- A reminder tapped while the app is closed is kept until the first screen is up, then acted on ("Tap to start" starts the list).
- Saving a list with Reminders on while reminders are not allowed says so in a message.
- Undo of "Remove list" brings the list back without its old calendar event and makes a new one when "Show in Calendar" is on.
- Command N and a tapped "in 10 minutes" reminder do nothing while a list is open for editing.
- Known, left as it is in 0.1: the shared file is read and written on the main thread (as in AMS Dive Log); the 7-list rule is not enforced when two devices merge; a calendar event in a calendar that is not in iCloud is doubled by a second device.

### Changed in 0.2 (16 Dec 2026) — file format 2
- A new task starts at 3 minutes (was 5). "Add task" stands at the right of its card.
- Time card: "Starts 07:00 · ends 07:45" at the left in the text colour; the time picker at the right.
- Front page top card: "<list> · <day> <time>" only.
- Repeat card: heading "Repeat", a choice Never / Weekly / Monthly (`ListEditor.mode`).
  - Never: with a start time, "On one day" and a date picker (as before).
  - Weekly: seven day buttons and "Every week / 2nd / 3rd / 4th week" (always shown). Save with no weekday: "Pick at least one weekday, or set Repeat to Never."
  - Monthly: a choice "On a date" / "On a weekday"; "Every month on the" and menus: the 1st…31st or "Last day" (`monthDay` 1…31, 32 = last day; a month without that day takes its last day), or First / Second / Third / Fourth / Last (`monthWeek` 1…5) and Monday…Sunday (`monthWeekday` 1…7).
  - Save keeps only the chosen way's picks (`shaped`): weekly clears the month fields; monthly clears weekdays, everyWeeks, weekAnchor and day.
- `BeastList.isMonthly`, `repeats` = weekly or monthly. `Schedule.isOn`: date = day of month equals min(monthDay, days in month); nth weekday = (day − 1) / 7 + 1 equals monthWeek, Last = day + 7 beyond the month's end. `nextStart` looks 70 days ahead.
- Texts: "Monthly · the 16th", "Monthly · last day", "1st Mon of the month", "Last Fri of the month".
- Calendar: monthly rule; the 29th–31st as "the last of the days 28…d" (set position −1), last day as day −1, nth weekday with its week number (Last = −1).
- File format 2 (three new list fields). A device still on 0.1 shows "Update this device first" once a 0.2 device has saved.
- Front page: the header is a rust panel (`Look.rust`) with the mark and "BEAST MODE" in ivory, centred. No buttons in it. The gear (46 pt, fur grey) sits at the bottom right of the window, above the safe area (`settingsButton`), and opens Settings.
- The Log is the first row of Settings ("Log · Every finished Beast Mode, newest first", identifier openLog) and opens over Settings. The front page has no Log button.

## 0.4 (16 Dec 2026) — front page
- Top panel "BEAST MODE" on blue 30537E (as the app icon), mark and words ivory.
- Start on a list card: only `play.fill`, 58 × 58 pt, in the list colour's ink straight on the card (no block, no word); spoken "Start <list name>".
- Settings: the cog alone (`gearshape.fill`, 30 pt, fur grey), no block behind it.
- New list: a round + (60 pt circle, maroon, ivory plus) in the middle of the bottom row, cog at the right; hidden at 7 lists (the count line then says so). The wide NEW LIST button under the lists is gone.

### Changed in 0.5 (16 Dec 2026) — the running screen
- No ring, no "Lists" button. Top row: "<list> · TASK n OF m" at the left, "End" at the right; the row of blocks; the task's name (heavy 38, orange, red when over — since 0.6.1 here at the top, it was under the clock); then the clock: the word LEFT / PAUSED / OVER TIME, the time in heavy 132 pt (shrinks to fit), a row of 24 teeth (`Tooth`, 26 pt high; lit = teeth × (1 − used), rounded up; all red when over), "of n min".
- DONE: 104 pt high, 56 pt letters (was 58 / 36). Under it four buttons in one row, symbol above word, 54 pt high: PAUSE / RESUME (P), 1 MIN (1; `RunCenter.addMinute`, one more minute per press; was 5 MIN, key 5), SKIP (S), PARAGON (N).
- The info panel is the last thing on the screen: "Next: <task> · n min" or "Last task", "Ends 07:42 · on time / n min late / early", and with AirPods listening "AirPods on: nod twice = Done" (or that Motion is not allowed); all in the soft grey, regular weight.
- PARAGON (`ParagonNote`): a sheet with Cancel and Send, a note box (Return = new line, Command Return = Send, Esc = Cancel). Send opens PARAGON's own quick-capture link `amspara://capture?text=<the note>&target=inbox` and says "Sent to PARAGON's Inbox." or "PARAGON did not open. Is it on this device?". The clock runs on. Nothing in PARAGON was changed.
- 0.6.2 top: the list's name centred, heavy 34 pt, ochre, one line (shrinks to fit); under it "TASK n OF m" heavy 24 pt, soft grey (before: one 18 pt line at the left with End at the right). Then the blocks and the task's name.
- 0.6.2 button row: PAUSE / SKIP / PARAGON / END (maroon, key E). End opens a box with NO words: the app icon drawn in place (`AppIconTile`: blue 30537E→22405F tile, beast F6C23A→F07A2A) and two buttons END (maroon) and CONTINUE (moss; Escape; a tap beside the box also continues). While the box shows, the clock screen takes no presses (Return cannot press Done) and the nod does not listen. END: the tasks left count as skipped, the Beast Mode is kept in the log, and the FRONT PAGE comes back — no summary (before 0.6.2: a confirmation with text, then the summary). The summary still shows after the last task is done or skipped.
- 0.6.1 buttons: DONE (104 pt); then 1 MIN alone, full width, blue (Storm), 34 pt letters, 70 pt high, key 1 (was one of four 54 pt buttons); then PAUSE / SKIP / PARAGON, 54 pt.
- 0.6.1 PARAGON note (`ParagonNote`, Core `ParagonLine` + rule test): Send writes ONE line to PARAGON's waiting list `capture-outbox.jsonl` in PARAGON's shared box (`group.com.schabbauer.amspara`; on the Mac `D24ENP83QQ.group.com.schabbauer.amspara`, own file `App/Config/App-macOS.entitlements`), added at the end in one step (O_APPEND), the same JSON as PARAGON's `CaptureItem` and AMS Seedboard's lines: id, text, target {"inbox":{}}, asTask true, createdAt ISO 8601. PARAGON does NOT open (before 0.6.1 it opened through `amspara://capture`); PARAGON files the line when it next opens. Text: "<note> — Beast Mode: <list> · <task>". The page shows "Added by itself: <list> · <task>". After Send: "Sent to PARAGON's Inbox. It is filed when PARAGON opens next."; if the box cannot be reached the page stays open with "Not sent: PARAGON's Inbox could not be reached. Your words are still here."
- Nod twice = Done (`HeadNod`, `BeastCore.NodDetector`): `CMHeadphoneMotionManager` reads the head's tilt (pitch) while a Beast Mode is on screen and not paused, when the device switch "Nod twice = Done" (Settings › AirPods, on by default, key `nodIsDone`) is on. A nod = the tilt leaves its rest position by at least 0.16 rad and is back within 0.10–0.80 s; two nods the same way within 1.4 s = Done, then 2.5 s of rest. A head that stays tilted becomes the new rest position. A short sound answers. Never in test runs. NSMotionUsageDescription is set.
- Summary: a small line "BEAST MODE DONE" with the mark, then the list's name in heavy 64 pt capitals in the list's colour (two lines at most). No "Run again".
- Nod listening also stops while the PARAGON note is open and while the app is not in front (scenePhase). Known limit: two quick glances down (each back within 0.8 s) also count, as the AirPods cannot tell them from nods.

## 0.7 (16 Dec 2026) - file format 3

Before: 0.6.4 (11). Now 0.7 (12). Both devices must be updated together: `AppData.currentFormat` is 3 (was 2). A device still on format 2 shows "Update this device first" once a format 3 device has saved. Merging two files keeps the higher format.

### 0.7.1 What is stored where (format 3)
- List (new fields): `sound` (`BackSound` name: "" none, rain, drums, clock, heartbeat), `hard` (true/false, false when missing), `playlist` (the Music playlist's name, "" none).
- Finished Beast Mode (new fields): `hard` (it ran in hard mode), `photo` (the proof photo's file name, or none).
- Settings in the file (new): `shouts` - the owner's own shouts. Not there (nil) = the seven the app came with; an empty list = no shout, only the task's name is said. Synced like the lists. Kept at most 30, each at most 120 letters, one line, no empty ones, no doubles (`QuoteBag.clean`).
- On this device only (not in the file, `Prefs`): the switches Call-outs, Voice commands, The beast pops up (all on from the start) and the three volumes `volumeVoice`, `volumeTones`, `volumeSound` (0 to 1, steps of 0.05, 1 from the start; 0 reads "Off"). Also the day of the last wink.
- Proof photo: one JPEG per Beast Mode, `Photos/<run id>.jpg`, in the folder beside the data file (iCloud when the store is). The run keeps only the name; a name must be a plain file name inside that folder (`Store.safePhotoName`). Photos are NOT in the safety copies (they hold the JSON only) and not in the change log.

### 0.7.2 New list (`NewListChooser`, `ListDraft`)
- The round + opens NEW LIST with five rows: Empty list, Talk it in, From a photo, Ready-made, From PARAGON. Empty opens an empty list page as before; Command N on the Mac still does the same. Each other way gives a `ListDraft`, which opens in the list page; nothing is saved until Save. The new list gets the first colour no other list has.
- A draft: every name tidied to one line, at most 60 letters (`ListDraft.tidy`); minutes 1 to 120 (`Limits.maxMinutes`); no empty names; at most 7 tasks, the rest counted as left out and said ("A list holds 7 tasks: n left out."). Default minutes 5. An empty draft opens with one empty task.
- Talk it in (`TalkIn`, `ListWords.fromSpeech`): START TALKING / DONE TALKING, words shown live, a preview "Your list" ("3 tasks - 18 min", and the name). At most 180 seconds, then it stops by itself. "Start again" clears. Asks for speech and microphone the first time; English (en-US) only. Words are worked out on the device when the device can; if not, Apple's speech service is used for this one step. "I heard no tasks. Try again." when nothing came out.
  - Name: the words before "list" when "list" is among the first 6 words ("Morning attack list ..."), or the words after "list called" / "list named" up to the next break. "A to-do list for 5 minutes" is a task, not a name. Leading filler (okay, um, so, first, and, then, next, also, finally, well, right, now ...) is dropped.
  - Tasks are cut at a full stop or comma, at "then", "after that" and "next" (not after the, a, my, this ...), and after a minutes phrase.
  - Minutes: "3 minutes", "5 min", "3min", "10m", number words up to ninety-nine ("five", "twenty five", "twenty-five"), "a/an" = 1, "1.5 hours", "2h", "half an hour" (30), "a quarter of an hour" (15), "an hour and a half" (90). Result 1 to 120. A minutes phrase after a break ("Make the bed. 3 minutes.") belongs to the task before. None = 5.
- From a photo (`PaperPhoto`, `ListWords.fromLines`): iPhone TAKE PHOTO (camera) and CHOOSE PHOTO; Mac CHOOSE PICTURE. The words are read on the device (Vision), line by line. The picture is not kept. One line = one task; list marks at the start (1. 2) - bullets, tick boxes) are dropped; lines with fewer than 2 letters are dropped. Minutes at the end ("Make bed 5", "Make bed - 5 min", "(10m)", "1.5 h") or at the start with a unit ("5 min make bed"); a bare number counts only when 1 to 120; none = 5. The first line is the name when it ends with ":" or is the only line in capitals. "No words found in the picture. Try a sharper photo." when nothing was read.
- Ready-made (`Starters`, invented): Morning attack (5 tasks), Kitchen reset (6), Desk clear-out (4), Deep work warm-up (5), Before a trip (7), Evening shutdown (5). Each opens as a draft.
- From PARAGON (`ParagonPicker`, `ParagonToday`): reads PARAGON's small file `widget-snapshot.json` in PARAGON's shared box (the same group as the PARAGON note), read-only, at most 200,000 bytes; only `items[].title` is needed (`noteTitle` and `dueText` are shown small when there). At most 8 actions shown, each tidied to 60 letters. The first 7 are ticked at the start; a tick circle in Storm blue; more than 7 cannot be ticked ("A list holds 7 tasks."). "USE n TASKS" makes the list "PARAGON today", 5 minutes each. "TICK AT LEAST ONE" when none. Messages: nothing there yet ("Open PARAGON once, then come back."), file unreadable, no actions today. PARAGON is never changed.

### 0.7.3 The list page: While it runs (`ListEditor`)
- A card "While it runs": Background sound (menu None, Rain, Drums, Ticking clock, Heartbeat), Music (a menu of the owner's playlists, or None), Hard mode (switch, maroon; "No Pause and no Skip while it runs. End still works.").
- Picking a background sound plays 3 seconds of it (2.5 s, then 0.5 s fade) when no run's loop is playing; it stops when the page closes.
- Playlists: iPhone asks for access to the music library the first time (`MPMediaLibrary`); Mac asks to control the Music app (Apple events; `NSAppleEventsUsageDescription`). Not allowed or failed: a line says so and the list keeps its name.
- Learned times (`Learned`, `LearnedHint`): the real seconds of the task in THIS list's finished Beast Modes (not removed), the task's name matched trimmed and ignoring capitals, only results marked Done (not Skipped) and at least 20 seconds; the newest 5; at least 3 needed. The middle value (of 4 or 2 results: the mean of the two middle ones) is rounded UP to whole minutes, 1 to 120. Shown as "Takes you about n min" with "USE n MIN" only when n differs from the minutes set; the line goes by itself once they match.
- Bottom of a saved list: Duplicate, Send, Remove list (a new list has none). Duplicate: "<name> 2", new ids, calendar off, the first colour no other list has; refused at 7 lists.
- Front page card: a lock and "Hard" beside the reminder and calendar marks. Press and hold (right-click on the Mac): Open, Duplicate, Send to a friend.

### 0.7.4 Sending a list (`SendList`, `ListShare`)
- Page SEND LIST: a picture card (the list's colour, the beast, "HARD MODE" if set, name, each task with its minutes, the total) with SEND AS PICTURE; SEND AS TEXT; SEND FOR BEAST MODE.
- Text: "<name> - <total> min", then "1. <task> - <n> min" for each, then "From Beast Mode". No private details.
- The file `<name>.beastlist` (name cleaned of / and :, at most 60 letters; "List" if empty), type `com.schabbauer.beastlist`. Its contents: JSON with `beastlist` = 1, `name`, `paint` (0 to 6), `sound`, `hard`, and `tasks` (name, minutes). No ids, start times, repeat, reminders, calendar or playlist.
- Opening one (`ListShare.decode`): REFUSED when it is larger than 20,000 bytes, is not JSON, lacks `beastlist` = 1 or `tasks`, or no task with a name is left ("That file is not a Beast Mode list."). Else: tasks without a name are skipped, at most 200 are looked at, then the rules of a draft apply (60 letters, 1 to 120 minutes, 7 tasks); an unknown colour is made 0 to 6; an unknown sound becomes None; `hard` false when missing. It opens as a new list in the list page and is never saved by itself. Refused with a line while a list runs, a summary shows, or another page is open ("Close the open list first, then open the file again.").
- The app itself cannot be sent: it is on the owner's TestFlight only.

### 0.7.5 Sound (`SoundDesk`, `BackgroundSound`, `BackSounds`, `Shout`, `Tones`)
- One owner of the iPhone's sound setting: `SoundDesk`. The shout, the call-outs, the loop and the microphone each tell it one fact (voice sounding, loop playing, microphone listening); it sets the session to fit all at once. The Mac has no session: the desk only turns the loop down and the microphone deaf while the voice sounds.
- States (iPhone): nothing going on = inactive (other apps' sound comes back), quiet everyday setting `.ambient`. Voice or tones only = `.playback` / `.voicePrompt`, other apps ducked, given back afterwards (as 0.6). Loop only = `.playback`, mixed with other apps, so the owner's music keeps playing under it. Microphone on = `.playAndRecord`, mixed, Bluetooth music in full quality (A2DP), loudspeaker when no headphones, and the iPhone's OWN microphone (AirPods' microphone would turn their music into phone-call quality). While the voice or a tone sounds on top of the loop or the microphone: other apps ducked, loop down to 30 % of its volume (0.25 s fade), microphone deaf; afterwards the session goes inactive for a moment (the only way other apps' sound comes back up) and straight back, the loop held for that moment.
- A phone call or another app's alarm: everything stops; when it is over and the run is still on and not paused, the loop and the listening come back. Headphones in or out keep the iPhone's own microphone. If the system's sound service restarts, every player and the microphone are made new. Never any sound, microphone or music in a test run (`Prefs.quiet`).
- Loops (`BackSounds`): made from plain sound waves in the app, 22,050 Hz, peak 0.6 of full scale, each about 10 seconds, repeating without a click. Rain: filtered noise with a slow swell, end cross-faded into the start. Drums: 100 beats a minute, a low kick on every beat (stronger on 1 and 3), a light hat between, 16 beats. Ticking clock: tick and tock at two pitches, one a second, 10 s. Heartbeat: lub-dub, 60 a minute, 10 beats. Volume: rain 0.30, the others 0.22, times the Background sound slider.
- The loop plays with the run: starts with it, pauses with Pause, stops at the end; it goes on with the screen dark. A run restored after the app was closed starts its loop again. If it cannot start: "The background sound could not start."
- Music (`Music`): the playlist starts with the list, pauses with Pause, goes on with it, stops at the end. Only music THIS run started is ever paused or played again. Not found: "The playlist "<name>" was not found in the Music app."
- Volumes (Settings > Volume): Voice = the shouts and the call-outs; Tones = the beep after a shout, the happy tones at the end, the soft note after a voice command; Background sound = the loop. Own music: the device's volume buttons.
- Shouts: the owner's list (up to 30, 120 letters each) or the seven; drawn like cards from a bag (each once before any again, never the same twice in a row at a bag's change); when the list changes the bag starts anew. Settings > Voice > Your shouts: ADD SHOUT, a text per shout with Hear and Remove, "Take the first seven back" (keeps "nothing chosen" so a later change of the built-in seven still shows), Cancel and Save (Cmd S). "No shouts: only the task's name is said."

### 0.7.6 Talking to the app while it runs (`VoiceCommands`, `VoiceWords`, `CallOuts`, `CallOutRule`)
- Voice commands, Settings > Voice, on from the start. Commands (`VoiceWords`): done (done, finished, next one), skip, one more minute (one/1 more minute, another minute, more time, add a/one/1 minute), pause (pause, wait), continue (continue, resume, go on). Only after the wake word "Beast" (also heard as beasts, best, bees, beat); the command must start and end within 4 words after it; only the LAST wake word in the text counts. Without it nothing counts, so the app's own shouts and music never act.
- When it listens: only with the switch on, only while a Beast Mode runs, only on the run screen with no note and no End question open, and only with the app in front - or, with a background sound playing, also with the screen dark. Also while paused (for "Beast, continue"). The microphone is OFF the moment the run ends or any of this stops being true; it is also off while the app's own voice or tones sound, with a fresh start after.
- Worked out on the device only: when the device cannot do that, it does not listen at all ("Voice commands don't work on this device.").
- A fresh request every 50 seconds, after every command and after every hiccup, so the same words never count twice. Back-off 0.7 s times the number of hiccups. Five hiccups in a row: it gives up for this run and says so (the microphone did not start / the words could not be worked out / the microphone kept changing).
- Each command does what its button does, then a soft low note answers (not when a shout or the happy tones answer already). Hard mode: "Hard mode: no Skip." / "Hard mode: no Pause." and nothing happens. "pause" never resumes; "continue" never pauses.
- The run screen shows a line with a microphone: "Say "Beast, done", "Beast, skip" or "Beast, one more minute"" (hard: without skip); a crossed microphone "Voice commands need the microphone allowed for Beast Mode" when it is not allowed. Asks for speech recognition and microphone the first time. Never in a test run.
- Call-outs (`CallOutRule`), Settings > Voice, on from the start: "Halfway." once, when half the planned time is used, only for tasks of 4 minutes or more; "One minute left." once, at 60 seconds left or less, only for tasks of 3 minutes or more. Nothing once over time. If both would come within 20 seconds of each other, only "One minute left." Each is said only within 20 seconds of its moment, so a phone that wakes up late never says it wrongly. After 1 MIN the planned time grows and "One minute left." may come again once it is true again. In front of the screen, and with the screen dark only while a background sound plays. A run restored after the app was closed gets its call-outs again.

### 0.7.7 The beast (`BeastPeek`, `PeekRule`, `BeastFace`)
- Four moods: nod "NICE.", yawn "STILL THERE?", roar "BEAST!", wink "LET'S GO.". Shown top right, 1.8 seconds (the roar 2.6), taps go through it.
- When (Settings > The beast, on from the start): after a Done that is the 1st, 4th, 7th, 10th ... of the run (never after Skip); after a pause of 120 seconds (once per pause); when the list ran to its end (every task Done or Skipped; not after End); once per calendar day when the app opens and no run is on. Never two pop-ups within 20 seconds. Never in a test run (pictures: `-show:beast-nod`, `-beast-yawn`, `-beast-roar`, `-beast-wink`).

### 0.7.8 Siri, Shortcuts, Action button (`BeastIntents`)
- App entity "List" (the owner's live lists) and the action "Start a list" (opens the app, starts the list the way a tapped "Tap to start" reminder does; "That list is not there any more." if it was removed). Phrases: "Start <list> in Beast Mode", "Start my <list> list in Beast Mode", "Beast Mode start <list>". After a cold start it waits up to 3 seconds for the lists. If another Beast Mode is running, that one is shown.
- iPhone Action button: Settings > Action Button > Shortcut > Beast Mode > Start a list.

### 0.7.9 After a run: the proof photo (`ProofPhoto`)
- On the summary, between the facts and DONE: ADD PROOF PHOTO (camera; Mac: ADD PROOF PICTURE, from a file). With a photo: Retake and Remove photo (Mac: Other picture and Remove picture). The photo shows on the summary and in the log (tap = big). A log row with a photo has a camera and "Photo".
- Made small before it is kept: at most 1600 pixels on the long side, JPEG quality 0.7, upright, with no camera details (place, time). Kept in `Photos/` (0.7.1); never in the safety copies or the change log.
- Photo not here yet (iCloud): "The photo is on its way from iCloud." (the app asks for it, never waits); "The photo is not on this device."; "The photo could not be shown." Camera not allowed: "Beast Mode may not use the camera. Allow it in the system's Settings - or pick a photo."
- Remove photo says "Photo removed." with Undo. Removing a Beast Mode from the log removes its photo file; at start, files of removed Beast Modes are cleared once.
- Hard mode on the summary and in the log: a lock and "HARD MODE" / "Hard mode".

### 0.7.10 Hard mode
- No Pause and no Skip while it runs: both buttons are not shown on the run screen (PARAGON and END share the row; keys P and S do nothing), and not by voice. End still works. The finished Beast Mode keeps `hard`.

### 0.7.11 Picture start words (tests and pictures only, with `-uiTesting`)
- `-open:<key>`: list, monthly, new, chooser, settings, log, guide, news, send, note. `-show:<key>`: talk, photo, ready, paragon (new list ways), learned (pretends 7 min), playlists, proof (an invented picture of a made bed), shouts (with `-open:settings`), beast-nod / beast-yawn / beast-roar / beast-wink. Also `-summary`, `-running`, `-day`, `-night`, and `-bottom` (a long page shows its lower half: the list page, the guide).
- How it works pictures: `guide-lists`, `guide-chooser`, `guide-list`, `guide-list-2`, `guide-while`, `guide-run`, `guide-voice`, `guide-summary`, `guide-proof`, `guide-send`, `guide-shouts` (day and night each). The beast part shows the live `BeastMoodsRow`; keys, Siri have no picture. A part without its picture shows its lines alone.

### 0.7.12 Signs added (see also "Signs in this app")
- Lock + "Hard" / "HARD MODE": hard mode. Blue tick circle: a PARAGON action chosen for the new list. Camera + "Photo": this Beast Mode has a proof photo. Microphone line on the run screen: listening for "Beast, ...".

### 0.7.13 Left open on purpose (not tried on a real device)
- Sound on a real iPhone: the loops' loudness, the ducking and the return of other apps' music, a phone call in the middle.
- AirPods: that their music stays in full quality while the iPhone's own microphone listens.
- Voice commands in a noisy room and with the screen dark for a whole list; the first-time permission questions.
- Siri phrases and the Action button.
- The Music app on the Mac: the playlist list, start, pause, and the permission question.
- Opening a `.beastlist` from Messages, Mail or AirDrop on both devices.
- The proof photo with a real camera and iCloud slow or offline; two devices changing the same Beast Mode's photo.
- Talk it in and From a photo with real voices and real handwriting.
- PARAGON's snapshot file as a real PARAGON writes it.

## 0.8 (16 Dec 2026) - file format 4

Before: 0.7 (12). Now 0.8 (13). Two things: a list's music comes from Spotify (Apple Music is gone), and lists can be archived. Both devices must be updated together: `AppData.currentFormat` is 4 (was 3). A device still on format 3 shows "Update this device first" once a format 4 device has saved.

### 0.8.1 What is stored where (format 4)
- List, changed: `playlist` now holds a Spotify playlist as `spotify:playlist:<22 letters and digits>`, "" = none. Anything else in that field (an Apple Music playlist NAME from 0.7) is read as "" when the file is read (`BeastList.init(from:)`), and is written back as "" at the next save. Nothing is migrated: the owner picks the Spotify playlist once per list.
- List, new: `playlistName` (the playlist's name as Spotify gave it, one line, at most 60 letters; "" = not known; always "" when `playlist` is ""), `archivedAt` (the moment the list was archived; not there = an everyday list).
- Both new fields merge like every other field: the whole record with the newer `changedAt` wins.
- A running Beast Mode (`ActiveRun`, this device only) keeps the list's `playlist` as before; a value that is no Spotify playlist is ignored.
- iPhone only, in the Keychain (service `ams.beastmode.spotify`, this device only, after first unlock): Spotify's access key with the time it was given. The time is when Spotify handed it over (seconds after it made it). It counts as gone after 50 minutes (Spotify's keys last an hour). Never in the data file, the log or a safety copy.
- A list sent to a friend (`.beastlist`) still carries no playlist.

### 0.8.2 The Spotify link rule (`SpotifyLink`, BeastCore)
- `playlistURI(from:)` takes what the owner pasted: `https://open.spotify.com/playlist/<id>` with anything after a `?` (also with `/intl-xx/` or `/user/<name>/` before `playlist`), or `spotify:playlist:<id>` (also `spotify:user:<name>:playlist:<id>`). It gives `spotify:playlist:<id>`.
- The link is found anywhere in the text, so Spotify's whole Share text ("Listen to … on Spotify: https://…") works; the result is always built anew from the id found, so nothing around it comes along.
- The id must be exactly 22 letters and digits (ASCII), not running on into more letters. A shorter rule would fire while a link is still being typed. A song, an album, another website (also `notopen.spotify.com`) or plain words give nothing.
- `shortLink(in:)` finds a short share link (`https://spotify.link/…`, `https://spotify.app.link/…`) when the text holds no full playlist link. The picker follows it (0.7 s after the last change, 10 s at most): the address it lands on, or else the small page it answers with, is searched with the same rule. While that runs: "Following the short link…". Leads nowhere: "That short link could not be followed. Use Share › Copy link to playlist in Spotify." A short link that lands on Spotify's page of something else (a song, an album, an artist) gives "That is not a Spotify playlist link"; such a page is never searched, because it names other playlists.
- `isPlaylistURI` is true only for exactly `spotify:playlist:` plus 22 letters and digits. Only such a value is ever kept in a list or handed to Spotify or to AppleScript (so it is data, never code).
- `webURL(of:)` gives `https://open.spotify.com/playlist/<id>` for asking the name.

### 0.8.3 The MUSIC page (`PlaylistRow`, `PlaylistPicker`)
- The list page's Music row shows "None", the playlist's name, or "Spotify playlist" when the name is not known.
- The page: Cancel (Esc on the Mac) and Done on top; nothing changes in the list until Done. One line says what the music does.
- A card with the playlist as it stands: its name with a small maroon button Remove (sets None), or "None" with "No music starts with this list."
- A card "Add a playlist" / "Another playlist": a text box "Spotify playlist link" and the system's Paste button. As soon as the box holds a whole playlist link it becomes the choice and the box empties. Other words in the box show "That is not a Spotify playlist link". A caption says where the link is in Spotify (••• › Share › Copy link to playlist).
- The name is fetched from `https://open.spotify.com/oembed?url=<playlist web address>` (its `title`; no sign-in, 10 seconds at most). While asking: "Asking Spotify for its name…". No answer: "Its name could not be fetched (no internet?). It still plays." and the name stays empty. A list that has a playlist but no name asks again when the page opens. Done before the answer keeps the playlist without a name; `Store.fillPlaylistNames` (after every Save of a list and whenever the app comes to the front, at most once in 10 minutes per playlist) asks again and keeps the name ON THIS DEVICE only (`PlaylistNames`, the newest 50) - the list itself is not saved for it, so it gets no new time stamp and a real change on another device can never lose against it. The Music row shows the list's own name, else the device's. The next real Save of the list writes the name into it.
- Spotify not on the device: a line "Spotify is not on this iPhone (Mac), so the music cannot start." The playlist can still be picked.
- iPhone: a caption says that Spotify opens for a moment when the list starts.
- The Mac needs the right to reach the internet for the name (`com.apple.security.network.client`, new in the Mac's entitlements).

### 0.8.4 Music while a list runs (`Music`, `MusicBox`)
- As in 0.7: the playlist starts with the list, pauses with Pause, plays on with Resume, is paused at the end (Done on the last task, or End). Only music THIS run started is ever paused or played again.
- Two facts are kept per run: Spotify was ASKED to play (then Pause and End may pause it), and the music REALLY started (iPhone: Spotify's answer came back with a key; Mac: Spotify's player state says playing). The second is kept on this device (`musicPlayedForRun`) so it is known after the app was closed in the middle of a run.
- A run restored after the app was closed: when its music had really started, Pause, Resume and End control it as before. When it had not, Spotify is not touched at all, and the run screen says "This list's music is not playing." with Play music.
- One asking at a time, told apart by a token: a new run or Play music takes over and the older asking's answer is dropped. An asking can never hang: the wait for the voice is 15 s at most, Spotify's opening 8 s at most. Play music is ignored only while a fresh asking (under 30 s) is out.
- Right before Spotify is touched the run is looked at again: over = nothing happens; paused = Spotify is not opened, the line reads "The music starts when the list goes on." and the playlist starts at Resume.
- A pause that came while Spotify was still being asked is followed at once. A start that arrives after the run is over is paused at once.
- Play music asks for the list's playlist. Only when this run's music had REALLY started does it let Spotify play on instead. After Spotify said no, the run no longer counts as asked.
- Every answer and every line is tied to the run it was asked for. Spotify's answer after it was opened carries that run (kept on the device as `musicOpenedForRun`, because the answer can arrive in a freshly started app; the restored run is then taken up first). A yes for the current run counts even when it comes after the 8 seconds ("Spotify did not start the music." then goes away). A yes for a run that is over pauses Spotify again, unless another run's own music is on. A line about a run that is over never shows on another run's screen: it goes to the front page.
- Mac: when the list is ended or paused in the moment Spotify is being started, Spotify is paused again at once; after a pause it counts as this run's music, so Resume plays on from there.
- After the run is over a line can no longer show on the run screen: it shows as a card on the front page (music note, the line, a small button OK) until OK or the next start. This is where "Spotify could not be paused from here. Pause the music in Spotify." lands when the music could not be stopped at the end.
- Trouble is never silent. The run screen shows a card with a music note and a plain line, above the bottom card: "Spotify is not on this iPhone (Mac), so the music cannot start."; "Spotify did not start the music."; "Spotify did not play on."; "The music is paused in Spotify."; "This list's music is not playing."; "The music starts when the list goes on."; "Spotify said: <its words>"; "Spotify did not allow Beast Mode to play music."; (Mac) "Beast Mode may not control Spotify. Allow it in System Settings › Privacy & Security › Automation."; "Spotify could not be paused from here. Pause the music in Spotify." Where trying again can help, a small button "Play music" (storm blue) sits next to the line: it starts the playlist, or lets Spotify play on when this run's music had started. The line goes when the music plays or the run ends.
- Never any Spotify, network or Keychain in a test or picture run (`Prefs.quiet`): the picker then shows the invented names "Morning power" / "Deep focus" and counts Spotify as installed.

### 0.8.5 iPhone: Spotify's iOS kit (`SpotifyRemote`)
- The package `spotify/ios-sdk`, exactly 5.0.1, product SpotifyiOS, linked for the iPhone only. Client ID `5f40f22788214d84a2c733054f588bb7` (a public id; no secret is in the app), redirect `amsbeastmode://spotify-callback`. `LSApplicationQueriesSchemes` has `spotify` (to know whether Spotify is installed). The recipe and its lessons come from AMS Workout Companion 3.7 to 3.7.2.
- Starting: always through Spotify itself (`authorizeAndPlayURI`): Spotify opens for a moment, starts the playlist and sends the owner back; the first time Spotify asks once for its permission. Reason: the kit's link dies while Spotify is paused or asleep, so a start through the link is not reliable.
- Before Spotify is asked, the app waits until its own voice is over (the shout at the start; at most 15 seconds) and 0.3 seconds more, so Spotify is not asked while the app holds the sound. Then, only with the app in front, Spotify is opened. Not in front by then (screen locked meanwhile): "Spotify did not start the music." with Play music.
- Spotify's answer comes back as `amsbeastmode://spotify-callback` and is taken first in `onOpenURL`, before the `.beastlist` handling. With a key in it: the key is saved and the link is made. Without: the line "Spotify said: …" or "Spotify did not allow …".
- Pause and Resume go through the kit's player when the link is up. When it is not, the link is made on demand with the saved key and the command goes out as soon as it is up. A command that fails on a link that looked alive drops the link and is tried once more. A Pause or Resume given within 10 seconds of opening Spotify waits for Spotify's answer; without one after 10 seconds the link is tried with the saved key, or the line is shown. A try to link that gets no answer within 8 seconds is given up (so a command never stays parked behind it), and the link is not let go in the background while a command is still on its way out.
- No link can be made (Spotify paused, asleep or closed, or the key is over): for Resume, Spotify is opened again the way a start does, with an empty address, so it plays on where it stopped - only with the app in front, else "The music is paused in Spotify." with Play music. For Pause (also the pause at the end, also with the screen dark): when another app's sound is still playing (`isOtherAudioPlaying`), the line "Spotify could not be paused from here. Pause the music in Spotify." shows - on the run screen, or on the front page once the list is over. When nothing else plays, nothing is said (a sleeping Spotify plays nothing).
- The kit lets go of the link when the app goes to the background and links again when it comes back, while a run owns music. For 10 seconds after Spotify was opened no second link is tried (its answer is on the way).
- The app's sound setting (`SoundDesk`) is unchanged: Spotify is another app's music, so it is ducked under the voice and comes back up afterwards, and the background sound and the microphone mix with it.

### 0.8.6 Mac: the Spotify app by AppleScript
- `tell application id "com.spotify.client" to play track "spotify:playlist:<id>"`, `… to pause` (only when Spotify is running), `… to play`. One script at a time, away from the main thread.
- Installed is asked from the system by Spotify's id (`com.spotify.client`). Not installed: the line above; nothing is run.
- "play track" can come back fine while nothing plays (Spotify was just opened by the asking). So after the asking the app waits 1.5 seconds and asks Spotify whether its `player state is playing`; if not, it asks once more and looks again after 3 seconds. Still not playing: "Spotify did not start the music." with Play music. Resume is checked the same way ("Spotify did not play on."). A pause that failed while Spotify still plays gives the "could not be paused" line.
- The Mac asks once whether Beast Mode may control Spotify (`NSAppleEventsUsageDescription`: "Beast Mode asks the Spotify app to start the playlist a list is set to, and to pause it and play it on with the list."). Answered No (error -1743): the "may not control Spotify" line.
- Entitlements (Mac file `App-macOS.entitlements`): `com.apple.security.automation.apple-events` stays; the Music app's scripting targets are gone; new `com.apple.security.temporary-exception.apple-events` = `com.spotify.client` (Spotify offers no scripting groups, so a sandboxed app needs this to reach it) and `com.apple.security.network.client`.
- Gone on both: the Music app code, `MediaPlayer`, `NSAppleMusicUsageDescription`.

### 0.8.7 Archive
- Where: the bottom of a saved list now has two rows of two buttons - Duplicate (storm), Send (orange) / Archive (ochre, archive box), Remove list (maroon). Press and hold a list on the front page: Open, Duplicate, Send to a friend, Archive.
- Archive (`Store.archive`) takes the list as it is SAVED (what was typed in the open page and not saved is dropped, as with Cancel), sets `archivedAt`, writes the log line "archived", says "<name> archived." with Undo (Undo = Bring back), and takes the list's calendar event out. The event's name is kept on the list only if the calendar could not be reached, for a later try: `Store.tidyArchivedCalendar` takes such events out whenever the app comes to the front, at start, and right after a calendar save that finished a moment after the archiving (Save, then Archive, quickly) - quietly, and only when Calendar access is already given (it never asks).
- An archived list: not on the front page, not in "the next start", no reminders (`Reminders.plan` gets the front-page lists only, and skips archived ones), never a next start (`Schedule.nextStart` gives none), no calendar event (`CalendarSync.apply` takes it out), not offered to Siri and Shortcuts and not started by them, not counted in the seven (`AppData.liveLists`, `AppData.isFull`). A Beast Mode of that list that is running goes on to its end.
- The log keeps every Beast Mode of an archived list unchanged. Safety copies hold archived lists like all others.
- Front page: with at least one archived list a small ochre button "Archived (n)" with the archive box sits under "n of 7 lists". It opens the Archived page.
- Archived page (`ArchivedPage`): the title, Done (Esc on the Mac; every change there happens at once, so there is no Cancel), one explaining line, then one card per archived list, newest archived first: the archive box in the list's colour, the name, "n tasks · m min · archived 16 Dec 2026", and two equal buttons Bring back (moss, turn-back arrow) and Remove (maroon, bin).
- Bring back (`Store.bringBack`): clears `archivedAt`, puts the list last on the front page, log line "brought back", "<name> is back."; with Show in Calendar on, a new calendar event is made (if that fails, the switch goes off and the reason is said). Reminders are planned again because the lists changed.
- With 7 lists on the front page: the page shows "7 of 7 lists on the front page. Archive or remove one there before you bring a list back." and Bring back changes nothing. The store refuses too ("7 of 7 lists. Archive or remove one first."), also when another device added a list meanwhile.
- Remove on the Archived page asks "Remove <name>?" ("The list goes for good. Beast Modes you already ran stay in the log."), then removes it with a tombstone like any list, and its calendar event if one is still known.
- When the last archived list leaves, the page closes by itself and the button on the front page is gone.
- Saving a list never counts archived lists; an archived list can always be saved (the calendar bookkeeping needs that).
- Two devices: archive on one and an edit on the other - the newer change wins as a whole, as for every field. A list open in the list page on one device while the other archives it: the page stays "EDIT LIST" (new = no such list at all), Save keeps the changes WITH the archived list (it is not brought back and not refused at 7) and says "<name> was archived on another device. Your changes are saved; it stays in Archived."; START BEAST MODE then saves but does not start, Duplicate saves but makes no copy. A duplicate is never archived.
- Reminders: the waiting reminders are planned anew whenever the lists change for any reason, also when another device's archiving arrives while the app is open or comes to the front. The app has no background sync, so a device whose app stays closed keeps the reminders it planned until it is opened. A tapped reminder (or a Siri start) of a list that is archived or gone says so: "<name> is archived. Bring it back from Archived to start it." / "That list is not there any more." (before: nothing happened).
- The wording at 7 lists is now "7 of 7 lists. Archive or remove one to add another." everywhere (before: "Remove one to add another.").

### 0.8.8 Tests
- BeastCore `Version08Tests`: the Spotify link rule (good links, a link inside Share text, short links, a link still being typed, a song, an album, another site, words, something tacked on); an old Apple Music name is read as none and the new fields survive writing and reading; archived lists are not counted in seven, are never scheduled, bring-back is blocked at seven, a removed archived list is in neither row.
- Screen test `ArchiveUITests.testArchiveAndBringBack` (invented lists): archive "Desk clear-out" from its list page, the count goes from 4 to 3, the Archived button shows, Bring back puts it back, the count is 4 and the button is gone.

### 0.8.9 Signs added
- Archive box: archives a list, or marks an archived one. Turn-back arrow: brings something back. Music note line on the run screen: the list's Spotify music did not start or play on.

### 0.8.10 Picture start words
- New: `-open:archived` (the Archived page), `-archivedOne` (one invented archived list, "Before a trip"), `-withMusic` (the first list gets the invented playlist "Morning power"). `-show:playlists` now opens the MUSIC page with the invented playlist "Morning power".
- How it works pictures retaken in 0.8, day and night: `guide-lists` (`-sample -archivedOne`, whole screen, 720 x 1426, new circle 7 on Archived (1)) and `guide-while` (`-sample -open:list -bottom -withMusic`, from "While it runs" to the four bottom buttons, 720 x 579; circles 1, 3, 6). `guide-list` shows the top of the list page, which did not change.

### 0.8.11 Left open on purpose (not tried on a real device)
- Spotify on a real iPhone: the simulator has no Spotify. Not tried: the jump to Spotify and back at the start, Spotify's first permission question, pause and resume through the link, the link after the screen was dark, the end of a list with the screen dark, the key running out after 55 minutes, and the music coming back up after a shout.
- Spotify on the Mac: the "control Spotify" question, start, pause, play on, and whether Apple's check accepts the temporary exception for Spotify in a TestFlight build.
- The name lookup with no internet; a private playlist (Spotify may give no name for it).
- Archive with two devices at the same moment; the calendar event of an archived list with Calendar access off.

## 0.9 (16 Dec 2026) - file format 4 (unchanged)

Before: 0.8 (13). Now 0.9 (14). Two things: a "now playing" line on the run screen, and a list set for one day moves to Archived by itself after a finished run. No stored field is new, so the file format stays 4.

### 0.9.1 Now playing (`Music.nowPlaying`, `Music.spotifyPlays`)
- A small line on the run screen: headphones, then "<song> · <artist>" (only the song when Spotify gives no artist), footnote size, semibold, soft colour, one line, cut at the end when too long. Accessibility id `nowPlaying`, read as "Now playing: …".
- Place: under the buttons, where the music's trouble line sits, above the bottom card. A trouble line (0.8.4) always wins: the song line shows only when there is none.
- Shown only while THIS run's Spotify music plays: the run is on and not paused, its music REALLY started (0.8.4), Spotify says it is not paused, and - on the iPhone, where Spotify tells it - the song comes from the list's playlist (`contextURI` equals the list's `spotify:playlist:…`). Otherwise there is no line. It goes at Pause, at the end and at a new start.
- iPhone (`SpotifyRemote`, `SPTAppRemotePlayerStateDelegate`): when the link comes up, the app asks the player state once and subscribes to its changes. Spotify is never opened for this, and no link is made for it: the link exists as in 0.8 (after a start, and again when the app comes to the front while the run's music is on). No link (failed, dropped, let go in the background) = no line.
- Mac: every 5 seconds while the run is on, its music has started and it is not paused, one AppleScript asks Spotify (only when it is running and `player state is playing`) for `name of current track` and `artist of current track`; on the same one-at-a-time queue as the other scripts, away from the main thread. Not playing or not running = no line. The Mac cannot tell which playlist a song is from.
- Names are made one line, at most 60 letters each (`ListDraft.tidy`). When the line shows and what it says is one rule in BeastCore (`NowPlayingRule.line`), tested.
- iPhone details: Spotify's state is read with care (the playlist address and the song can be missing; a missing one is "no playlist told" / "no song", never a crash). If Spotify refuses to tell its changes, the app asks once more after a second; refused again, no line shows until the link is made anew (a song that never changes would be wrong). After a Resume that went through the link, the state is asked afresh 0.7 seconds later.
- Mac details: the song is also asked at once when the music has started and 1.2 seconds after Resume, not only every 5 seconds; at Pause the line goes at once. Every AppleScript is compiled once and kept, and run on the one serial queue.
- Pictures and tests: Spotify is never asked. `-nowPlaying` (with `-running`) shows the invented "Iron Morning · The Invented Band".

### 0.9.2 Archive after it is done (`ArchiveRule.afterRun`, `RunCenter.end`)
- The rule (BeastCore): a list is archived after a run when the run was completed (the last task ticked Done or Skipped - by button, key, nod or voice), the list is a real one-off - Repeat: Never WITH a start time and its one day (`startMinute` and `day` both set) - the run STARTED on that day or later (a try-out run before its day does not count; `startedOn >= day`), and it is neither archived nor removed. Not after End (also the End that skips the rest). Never a Weekly or Monthly list. Never a list without a start time: that one is started by hand, again and again, and stays.
- When: right after the finished Beast Mode is kept in the log. The list as it is stored is archived exactly as Archive does (0.8.7): `archivedAt` set, off the front page, reminders planned anew without it, its calendar event taken out, no Siri start, not one of the seven. The log line reads "archived after its run". No message at the bottom of the screen: the summary says it.
- If the list is gone or already archived by then (another device), nothing happens.
- Summary: a card between the facts and the proof photo: the archive box (ochre), "Moved to Archived", under it "It was set for one day, and it is done.", and a small moss button Undo (turn-back arrow). Ids `movedToArchived`, `movedToArchivedUndo`.
- Undo = Bring back (0.8.7): the list returns last on the front page, with a new calendar event when Show in Calendar is on, and "<name> is back." shows. At 7 lists it is refused with "7 of 7 lists. Archive or remove one first." and the card stays. After Undo the card is gone.
- App closed while that summary was on: the list's id is kept on the device (`movedToArchiveList`, cleared when the summary is closed or Undo is used). At the next start the front page shows a card once: archive box, "<name> moved to Archived after its run.", Undo and OK (ids `archiveNote`, `archiveNoteUndo`, `archiveNoteOK`). It goes with OK, Undo or the next start of a list, and is not shown again.
- Mac: Done on the summary shares the Return key with Done on the run screen. A Return that is a key repeat, or that comes within 1 second of the summary showing, is ignored, so the summary (and this card) is not closed unseen. A click always works.
- The card belongs to the run that just ended: it is gone once the summary is closed or another list starts. The list can then still be brought back from Archived (n).
- A run restored after the app was closed and then finished is treated the same. A device still on 0.8 does not archive by itself, and shows a list archived by a 0.9 device as archived (same format).

### 0.9.3 Tests
- BeastCore `Version08Tests.testArchiveAfterRun`: a list set for one day with a time → archived after a finished run on its day or later; run before its day → not; without a start time → not; ended with End → not; weekly, monthly, already archived → not.
- Screen test `ArchiveAfterRunUITests`: build a one-task list with a start time and no repeat, run it to its end, the summary shows `movedToArchived`, Undo makes it go, and the list is on the front page ("1 of 7 lists", no Archived button).

- BeastCore `testNowPlayingLine`: song and artist, song alone, not before the music started, not while the run or Spotify is paused, not without a song, not for other music than the list's playlist.

### 0.9.4 Signs added, pictures
- Headphones + song: what this run's Spotify music plays now. The archive box on the summary: the list moved to Archived.
- Picture start words new: `-nowPlaying`, `-movedToArchive` (with `-summary`).
- No guide picture was retaken: `guide-run` and `guide-summary` show a run without music and a repeating list, where neither new line appears.

### 0.9.5 Left open on purpose (not tried on a real device)
- Now playing with a real Spotify on the iPhone (the subscription, the playlist check, the line after the screen was dark) and on the Mac (the 5-second asking, a song name with unusual letters).
- Archive after a run with two devices open at the same moment. Known and left: when the other device changes the list (for instance gives it a new day) in the very moment the run ends here, this device still archives it from what it knew; the newer change wins the merge as a whole, so the list may come back un-archived, or the other device's change may be lost. Rare; not handled.

## 0.10 (16 Dec 2026) - file format 4 (unchanged)

Before: 0.9 (14). Now 0.10 (15). Two things: a Next song button on the run screen, and Run again for archived one-day lists. No stored field is new, so the file format stays 4.

### 0.10.1 Next song (`Music.nextSong`, `MusicBox.next`, `SpotifyRemote.next`)
- A small button to the right of the now-playing line (0.9.1): two arrows forward (`forward.fill`) and the words "Next song", same small size and colour as Play music. Id `nextSong`. It exists only while the song line shows (so: this run's Spotify music plays, the run is not paused, no trouble line).
- Mac key: M (no modifier), shown on the button and listed in All keys under "In a running Beast Mode" as "Next song (while the song line shows)". M was free: the run screen uses Return, 1, P, S, N, E and Esc.
- iPhone: `skipToNext` over the link that is already up. No link is made and Spotify is never opened for it. No link, or Spotify answers with an error: the trouble line. On success the state is asked afresh after 0.7 s (Spotify also tells the change by itself).
- Mac: one kept AppleScript on the serial queue: if Spotify is running, `next track`. Not running or an error: the trouble line; not permitted (-1743): the usual "not allowed" line. On success the song is asked again after 0.7 s.
- Trouble line: "Spotify did not skip to the next song.", in the place of the song line (music note mark, no Play music button), for 6 seconds, then it goes by itself if it is still that line - the music plays on, nothing needs a retry. It never lands on another run.
- iPhone, error answer: the link is dropped and the song line hidden (as `send` does for a dead link), then the trouble line.
- After a successful skip the app looks twice, 1.2 s and 4 s after the skip: only if Spotify is not playing BOTH times (the last song of the playlist was skipped; a Spotify that is just slow is not), the line "The playlist has ended." shows in place of the song line and stays (no Play music button) until this run's music is seen playing again - then it is cleared and the song line is back; not while the run is paused or another trouble line shows.
- It does not touch the task, its clock or the log. Skip (the task, `forward.end.fill`, key S) and Next song (the music, `forward.fill`, key M) are two marks with two meanings. Hard mode keeps Next song.
- Pictures and tests (`Prefs.quiet`): the button shows with `-nowPlaying`, and does nothing.

### 0.10.2 Run again (`ArchiveRule.canRunAgain`, `ArchiveRule.nextDay`, `ArchivedPage`, `ListEditor(runAgain:)`)
- On the Archived page, a row has a full-width button "Run again on a new day" (round arrow `arrow.clockwise`, id `runAgain`) above Bring back and Remove - only when the list is a one-off: archived, Repeat: Never, with a start time and its one day (`canRunAgain`).
- It opens the list's page (title RUN AGAIN) with a draft: the stored list, not archived, its day set by `nextDay(minute:now:)` - today while its start time is still ahead (strictly later than now), else tomorrow. A card on top says: "Pick its day and time. Save brings the list back from Archived; Cancel leaves it there." (id `runAgainHint`). Everything can be changed. START BEAST MODE and the lower buttons (Duplicate, Send, Archive, Remove) are not on this page.
- Nothing is stored until Save. Cancel (Esc): the list stays archived, unchanged.
- Save: the usual checks of the list page, then the list is stored un-archived with the new day, last on the front page; "<name> is back." shows; reminders are planned anew and, with Show in Calendar on, the calendar event is made for the new day (the same path as any Save). The page closes, and the Archived page closes too, so the front page shows the list. If Repeat was changed to Weekly or Monthly on that page, it is saved as such.
- A one-day start must be ahead at Save: if day + time is not later than now (the page stood open, or the time was changed), a day NOT picked by hand on this page is set by `nextDay` again; a day picked by hand is refused with "That day and time are already past. Pick a later day or time.".
- If the list was changed on another device while the page was open, the usual warning is kept and joined: "This was changed on another device while you edited. Your version is saved. <name> is back.". If another device already brought it back, it keeps its place on the front page (its stored order).
- Refused: with 7 lists on the front page - on the Archived page already, with "7 of 7 lists on the front page. Archive or remove one there before you bring a list back." (and again at Save, "7 of 7 lists. Archive or remove one to add another.", if the front page filled meanwhile); on a device that needs the update ("Update this device first."); when the list was removed on another device meanwhile ("This list was removed on another device."). Brought back on another device meanwhile: Save just saves the changes.
- The same `nextDay` rule now also sets the day of a new one-day list saved without a picked day (before: the same rule, written out in the list page).
- Picture start word `-archivedOne`: the invented archived list is now a one-off (28 Nov 2026, 18:00), so its row shows Run again.

### 0.10.3 Tests
- BeastCore `Version08Tests.testRunAgainNextDay`: a time one minute ahead → today; the very minute and an earlier time → tomorrow (also over the turn of the year); Run again only for an archived list with one day and a time.
- Screen test `RunAgainUITests`: Archived → Run again → the page with RUN AGAIN → Save → the list is on the front page ("5 of 7 lists"), no Archived button.

### 0.10.4 Signs added, pictures
- Two arrows forward + "Next song": the next song. Round arrow + "Run again": an archived one-day list gets a new day and comes back.
- No guide picture was retaken: `guide-run` shows a run without music (no song line, so no button), and the Archived page is in no picture.

### 0.10.5 Left open on purpose (not tried on a real device)
- Next song against a real Spotify, iPhone and Mac (the skip itself, the 6-second line, M on the Mac).
- Known and left (old two-device case): two devices saving the same list in the same moment - the whole record with the newer change wins, the other device's change is in the log only.
- Run again with a real calendar event and real reminders; two devices: one runs a list again while the other removes or changes it in the same moment (whole-record merge, the newer change wins).

## 0.11 (16 Dec 2026) - file format 4 (unchanged)

Before: 0.10 (15). Now 0.11 (16). One thing: Music off / Music on on the run screen. No stored field is new (the switch is kept on the device only), so the file format stays 4.

### 0.11.1 Music off (`Music.isOff`, `Music.turnOff`, `Music.turnOn`, `MusicOffRule`, `NowPlayingRule.line(musicOff:)`)
- Layout change: the now-playing line (0.9.1) has its own row; under it two equally wide small buttons: Next song (0.10.1) and Music off (`speaker.slash.fill` + "Music off", ochre, id `musicOff`). Three things did not fit one iPhone row. Music off is there exactly while the song line shows.
- Music off: the switch is set for this run, the song line goes, and Spotify is paused (the same path as Pause: iPhone over the link, Mac by AppleScript; the same trouble lines if it cannot be paused).
- While off: the list's Pause and Resume do not touch Spotify (`MusicOffRule.followsThePause`); no song line (`NowPlayingRule.line` gives nil with `musicOff`); the Mac does not ask for the song; "The playlist has ended." and "Spotify did not play on." are not raised. End does not touch Spotify then (see below).
- In place of the song row: speaker crossed out + "Music is off for this run" (soft, id `musicIsOff`) and a small blue button Music on (single note `music.note` + "Music on", id `musicOn`). A trouble line still comes first.
- Music on: the switch is cleared; if the list is not paused Spotify plays on from where it was (`resume`, as after a Pause: iPhone wakes Spotify with the app in front if the link is gone); if the list is paused, the music plays when the list goes on (`MusicOffRule.playsAtOnce`). "Play music" on a trouble line also clears the switch.
- If the pause behind Music off fails (any trouble line for this run while the switch is on), the switch is cleared (the music is not counted as off) and the trouble line shows as usual. Music off also drops a start that is still being asked.
- Music on while the list is paused: a quiet line with the single note, "Music starts when the list goes on." (id `musicWaits`), until the list is paused/resumed, ended or another run starts.
- At the end of a run whose music is off, Spotify is not paused again (it is paused already; other music he started by hand is left alone).
- Mac key: O (no modifier) for both buttons - only one of them is on screen at a time - shown on the buttons and in All keys: "Music off, or on again (Spotify, this run)". O was free: the run screen uses Return, 1, P, S, N, E, M and Esc.
- Remembered across a relaunch: the run's id is kept on the device (`musicOffForRun`), set when switched off, removed when switched on, at the start of any run and at the end. A restored run whose music had really started (0.8.4) and whose id matches is off again; Music on is offered.
- It counts for one run on one device. Nothing of the list changes; the next run starts its music as always.
- Pictures and tests (`Prefs.quiet`): with `-nowPlaying` the buttons show; Music off and Music on only flip the switch, Spotify is never touched.

### 0.11.2 Tests
- BeastCore `testNowPlayingLine` extended: no song line while the music is off; the list's Pause/Resume follow only when the music is the app's and not off; Music on plays at once only when the list is not paused.
- No new screen test (no new screen); the ids are `musicOff`, `musicIsOff`, `musicOn`.

### 0.11.3 Signs added, pictures
- Crossed-out speaker + "Music off": the list's Spotify music is off for this run. Single note + "Music on": brings it back.
- No guide picture was retaken: `guide-run` shows a run without music.

### 0.11.4 Left open on purpose (not tried on a real device)
- Music off / on against a real Spotify on iPhone and Mac; off, then the app closed and opened again mid-run; music started by hand in Spotify while it is off here (the app leaves it alone and shows no song line).

## 0.11.1 (17 Dec 2026) - file format 4 (unchanged)

Before: 0.11 (16). Now 0.11.1 (17). One fix: a device could show "Waiting for iCloud" without end (seen on the iPhone since 0.8, both devices on 0.11), and its changes never reached the shared file. The cause on that iPhone is not proven; what could keep a device waiting is closed, and the device now says and writes down why it waits.

### 0.11.1.1 What could keep a device in `.waiting` (found by reading the code)
- `load()` was called again only by iCloud's signals (the file presenter, the metadata query) and by the app coming to the front. With no signal, nothing looked again: `saveNow` returns before `retrySoon` while the shared file has not been read.
- `readShared()` gave "cannot be read" whenever the download status was not "current" (`sharedIsLocal`), and trusted `startDownloadingUbiquitousItem` alone to change that.
- iCloud's facts were asked of the one address kept for the app's whole life (`dataURL`); a kept address can go on giving its first answers. All such questions now go through a new address each time (`freshURL`).
- A failed read inside the coordinator (`Data(contentsOf:)` throwing) was swallowed without its reason.

### 0.11.1.2 Never wait forever (`lookAfterTheWait`, `waitTick`, `readAnyway`, `tookAnyway`, `took`)
- After every `load()`: while the shared file is not read and the state is `.waiting` or `.looking`, a ticker runs every `waitLimit` (20 s): it asks iCloud again to send the file (`startDownloadingUbiquitousItem`, never an eviction) and calls `load()`. It stops as soon as the file is read or known absent. (`.looking` only gets the repeated `load()`; "there is no file" is still never decided by a timer on an empty device.)
- Still `.waiting` after 20 s: the file is read anyway - a coordinated read (`NSFileCoordinator.coordinate(with:queue:)`, reading intent, without the "status is current" guard), which makes iCloud fetch a file that is not on the device. It runs away from the main thread, one at a time, and is given up after 45 s ("iCloud did not hand the file over within 45 seconds"); the next tick starts a new one.
- What it reads goes the same way as every read: decoded → merged with what the device holds (`AppData.merged`, never a replace), state `.ready`, a save scheduled; not decodable → parked under Safety copies, state `.damaged`, never written over; empty or an error → still waiting, with that reason.
- Saving: `saveNow` still holds a save back while iCloud reports a newer version that is not here. New: held back for 20 s → the same read-anyway; within 30 s after such a read the write goes ahead. The write itself is unchanged: coordinated, `.forMerging`, merging with what is on disk inside the coordination, never over bytes it could not read.
- Screen tests (`-uiTesting`) run no ticker.

### 0.11.1.3 Saying why (`waitReason`, `readAgain`)
- The waiting message ends with " Why: <reason>. The app tries again every 20 seconds." Reasons: "iCloud has not sent the file to this device yet" (not on the device; a stand-in or iCloud's list says it exists), "iCloud has not sent the file yet" (there, status not downloaded), "iCloud reports a newer copy that it has not sent yet" (status "downloaded", not "current"), each with " (the download failed: <iCloud's words>)" when iCloud reports an error; "the file could not be opened: <error>" (the coordinator's or the read's error); "iCloud did not hand the file over within 45 seconds"; "iCloud handed over an empty file".
- A button "Read again" in that message (id `readAgain`, only in `.waiting`): one `load()` now and, if still waiting, the read-anyway at once. A short line confirms ("Asked iCloud for the file again." / "Read. Your lists are joined.").

### 0.11.1.4 The wait note (`writeWaitNote`)
- While a device waits it writes "<device name> wait.txt" into the shared `Data/Log` folder, anew at each try (at most every 20 s), so it can be read from another device if iCloud uploads at all. It is left there after the wait ends (the last state before it ended).
- Lines: time, device, app version and build, state and since when, the reason shown, in iCloud, file exists, its size and date, stand-in exists, downloading status, is downloading, downloading error (domain, code, words), is uploaded, unresolved conflicts, error opening the file, read-anyway under way, iCloud's list known / holds the file, number of lists and runs on the device, changes waiting to be shared. Nothing of the lists' content.

### 0.11.1.5 Tests
- Store drill (`-storeDrill:<file>`, debug build), new block 12 with a device for which "newest version is here" never comes true (`drillNeverCurrent`): 12a it waits and says why; 12b nothing is written to the shared file while waiting; 12c after the limit the file is read anyway and merged with what was typed meanwhile; 12d then both are in the shared file; 12e a damaged file read anyway is never written over. All 43 checks pass.

### 0.11.1.6 Left open on purpose
- The real cause on the owner's iPhone is not known; nothing here ran against a real iCloud. The wait note and the reason in the message are there to tell it.
- If iCloud on a device neither downloads nor uploads at all, the app cannot repair that: the message then keeps its reason, and the wait note does not arrive on the other device (which is itself the finding).

### 0.11.1.7 After the review (same version)
- Read before, not current now: `load()` no longer stops silently at "status not current" once the file was read. It notes since when (`staleSince`; the fast path of `load()` is skipped while not current), and after 20 s reads anyway - on an iCloud signal at most every 20 s, by the ticker every 60 s - so another device's changes still arrive. Cleared by a normal read or when the status is current again.
- The ticker: at least 1 s between tries (a limit of 0 never spins). Waiting: every 20 s for the first 15 tries, then every 60 s. Looking: 3 tries at 20 s, then every 60 s. Read before but not current: first after 20 s, then every 60 s. It stops in `startWithoutWaiting` and `keepThisDevice` too. A held-back save asks for a read-anyway at most once a minute.
- The write after a read-anyway, while the status is still not current (`shareAnyway`, `sharedAnyway`): asynchronous (`coordinate(with:queue:)`, writing intent, `.forMerging`), away from the main thread, one at a time, given up after 30 s - then the change stays held on the device and is tried again, and the save line says "iCloud did not take the change within 30 seconds; it stays on this device and is tried again." (cleared by the next save that works); the app never blocks. Same rules as `saveNow`: merged with what is on disk, bytes that cannot be decoded are parked first (inside the write, before anything is written over them; if they cannot be parked, nothing is written), a file that cannot be read is not written, a newer format is not written. A change made on the device while the write was out is saved in a next round. When the status IS current, saving is unchanged (the ordinary write).
- An empty file handed over by the read-anyway is treated as "no file", exactly as in the ordinary read (`foundAbsent`).
- Read again says how it stands: "Read. Your lists are joined." / "The shared file was read, but it is damaged. See the message at the top." / "iCloud lists no file right now. Still looking." / "Asked iCloud for the file again. This can take a minute."
- The wait note is named "<device name> <short device id> wait.txt", its facts are gathered on the main thread and written away from it, and when the wait is over it is written once more, starting "the wait is over - ready at <time>".
- The store drill covers the blocking variants only (a plain folder): the asynchronous read, the asynchronous write and their time limits cannot be drilled there.

## 0.11.2 (26 Dec 2026) - file format 4 (unchanged)

Before: 0.11.1 (17). Now 0.11.2 (18). Only the reminder code changes.
- `NoticeQueue`: every change to the planned notifications runs on one serial background queue. `replace(_:mine:done:)` removes only ids no longer wanted, then adds (the same id replaces in place). Before: `removeAllPendingNotificationRequests` on the main thread, then add.
- `Reminders.plan(listsKnown:)`: while the lists have not been read and the device holds none, planned `list-` requests stay.
- A request that could not be added: "The reminders could not be planned: <why>" (not allowed is shown in Settings, as before).
- Settings, ALLOW REMINDERS: when allowed, everything is planned at once.
- A tapped reminder (list, start, "Time is up") while a page is open (`RunCenter.whenPageCloses`), in the order tapped: Settings, log, guide, What's new, Archived, Send and All keys close by themselves (`beastClosePages`) and the tap goes on. The list editor, the new-list chooser, the shouts editor and the note to PARAGON (`holdsReminders`) stay: a line under the title says that the reminder waits (`reminderWaits`), and it goes on when the page is closed. A start that waited more than 10 minutes is dropped, with a message. "Time is up" with no run going: "That Beast Mode is over."
- Each change also asks the system to stay awake until it is done, and keeps the planned ids on the device (`noticeQueue.planned`), so old ones can be removed even when the system does not say what waits.
- The notification delegate answers on the main thread, after the tap was handed over.
- No new mark or colour meaning.

## 0.11.3 (31 Dec 2026) - boxes round the fields, file format 4 (unchanged)

The list name (with the heading Name), each task name and each shout use `SeenFieldStyle` (`App/Sources/SeenBox.swift`): a filled box with a thin frame, day and night. The name box has the page colour behind it, so it reads on all seven list colours. The playlist link and the note to PARAGON keep their own filled boxes.

## 0.11.4 (1 Jan 2027) - two more boxes, file format 4 (unchanged)

The note to PARAGON (hint: What PARAGON should keep) and the playlist link wear `SeenBox` too; this replaces the last sentence of 0.11.3. The box's edge starts typing.

## 0.11.5 (build 21), 2 Jan 2027: repairs

- Found by reading the code, never seen happening. `Store.load()`, no file found, this device holds records, 45 seconds without iCloud's list: the store goes on, but the first write waits (`unlisted`) until iCloud has listed its folder or the file turns up. The device's own copy is written as always; it looks again every 20 seconds. "No file" counts only 30 seconds after iCloud's first empty answer, because a new device's first list is often empty; a file that iCloud lists but has not brought yet holds the write too. "Start without waiting" goes the same way.
