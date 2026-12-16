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

No widget other than the Lock Screen clock. No import. The Lock Screen clock is for the iPhone only. A reminder's sound comes from the system alarm; with reminders not allowed there is no sound when a task's time is up.

## 16. One colour, one meaning

- Red (`Look.over`) means only "over its time": the running clock, the block of the task that is on, and a real time above the planned time in the summary and the log. A missing name or task in the editor is written in maroon.
- Plum (`Look.skipped`, B 6B3A6E by day, A974AD by night) means only "skipped".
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
