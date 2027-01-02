import Foundation

struct WhatsNewGroup: Identifiable { let title: String; let symbol: String; let lines: [String]; var id: String { title } }
struct WhatsNewVersion: Identifiable { let number: String; let date: String; let groups: [WhatsNewGroup]; var id: String { number } }

/// Every version, newest first.
enum WhatsNewList {
    static let versions: [WhatsNewVersion] = [
        WhatsNewVersion(number: "0.11.5", date: "2 Jan 2027", groups: [
            WhatsNewGroup(title: "Repairs", symbol: "wrench.adjustable", lines: [
                "Fixed: On a new device with a slow start of iCloud, the app now waits for iCloud's answer before it saves there. Before: after 45 seconds it could make a second data file beside the real one, and what stood in it could be missed. Your change is always kept on the device itself meanwhile.",
            ]),
        ]),
        WhatsNewVersion(number: "0.11.4", date: "1 Jan 2027", groups: [
            WhatsNewGroup(title: "Two boxes that were missed", symbol: "character.cursor.ibeam", lines: [
                "Missed in 0.11.3: the note to PARAGON during a run and the Spotify playlist link had only a pale fill. Now both stand in a box with a clear edge, and the empty note says What PARAGON should keep.",
                "A tap or click on the edge of a box starts typing too.",
                "Your lists and the file format (4) are unchanged.",
            ]),
        ]),
        WhatsNewVersion(number: "0.11.3", date: "31 Dec 2026", groups: [
            WhatsNewGroup(title: "Boxes you can see", symbol: "character.cursor.ibeam", lines: [
                "Fixed: the name of a list, each task and each shout now stand in a box of their own. Before: the words stood bare on the coloured card or row, so it was not clear where to type.",
                "The list's name has the word Name above it. Before: only the example Morning attack.",
                "Your lists and the file format (4) are unchanged.",
            ]),
        ]),
        WhatsNewVersion(number: "0.11.2", date: "26 Dec 2026", groups: [
            WhatsNewGroup(title: "Reminders you can rely on", symbol: "bell.fill", lines: [
                "Fixed: a reminder that is still wanted is never taken away first any more. Before, the app took all planned reminders away and set them again, so closing it at that moment could lose some. Now each one is replaced in its place.",
                "Fixed: planning reminders no longer holds up the screen when the system is slow to answer. Before, the app could stand still for a moment. Now it happens in the background, one change after the other.",
                "Fixed: after you allow reminders in Settings, your lists' reminders are planned at once. Before, on the Mac they were planned only at the next change or the next time you came back to the app.",
                "Fixed: a reminder tapped while a page was open did nothing. Now Settings, the log, the guide and other pages without typing close by themselves and its list opens. A list you are editing, a new list, your shouts and a note to PARAGON stay open: the page says that the reminder waits, and it goes on when you close the page. Nothing you were typing is lost.",
                "Fixed: a tap on Time is up for a Beast Mode that has ended now says so. Before, nothing happened.",
                "Fixed: a start reminder, or Time is up, tapped while a page is open does the same. A start that has waited more than 10 minutes is dropped, and the app says so. Before, the clock could run unseen under the page.",
                "New: if a reminder could not be planned, the app says so and why. Before, it said nothing.",
                "Your lists and the file format (4) are unchanged.",
            ]),
        ]),
        WhatsNewVersion(number: "0.11.1", date: "17 Dec 2026", groups: [
            WhatsNewGroup(title: "Waiting for iCloud no longer lasts for ever", symbol: "icloud.fill", lines: [
                "Fixed: a device could show Waiting for iCloud without end, and its changes never reached the other device. Before, the app waited until iCloud said the newest file had arrived, and looked again only when iCloud sent a signal or the app came to the front.",
                "Now the app tries again by itself every 20 seconds while it waits, and asks iCloud each time to send the file.",
                "After 20 seconds of waiting it reads the file anyway, in a way that makes iCloud fetch it. What it reads is joined with what the device holds, as always. Nothing is replaced.",
                "The same for saving: if iCloud holds a save back for more than 20 seconds because it reports a newer copy, the app reads that copy itself, joins it and then saves. That save runs in the background and is given up after 30 seconds, so the app never freezes; the change stays on the device and is tried again.",
                "Also after the lists were read: if iCloud later reports a newer copy and does not send it, the app reads it itself, once a minute, so changes from the other device still arrive.",
                "The safety rules are unchanged: a file that cannot be read is never written over, and a damaged file is set aside under Safety copies.",
                "The waiting message now says why, in plain words: iCloud has not sent the file yet, iCloud reports a newer copy that it has not sent yet, or the file could not be opened, with the reason iCloud gives.",
                "New in that message: a button Read again. It tries at once and says how it stands.",
                "A likely cause is fixed too: the app could go on using iCloud's first answer about the file (not here yet) instead of asking afresh each time.",
                "While a device waits, it writes a small note into the shared Log folder, named after the device and ending in wait.txt. When the wait is over, the note says so, with the time. It holds facts about the file only (is it there, what iCloud reports, which error), never anything of your lists. It helps to find the cause if a device still waits.",
                "The file format is unchanged (4).",
            ]),
        ]),
        WhatsNewVersion(number: "0.11", date: "16 Dec 2026", groups: [
            WhatsNewGroup(title: "Music off", symbol: "speaker.slash.fill", lines: [
                "New on the run screen: a small button Music off, beside Next song. It pauses Spotify for the rest of this Beast Mode. Before, the only way was to open Spotify, and the next Resume of the list started the music again.",
                "While the music is off, Pause and Resume of the list leave Spotify alone. The song line and Next song are hidden.",
                "In their place: the line Music is off for this run, and a button Music on. Music on plays on from where it was.",
                "Music on while the list is paused only sets the switch back: the line Music starts when the list goes on shows, and the music plays when it does.",
                "If Spotify could not be paused, the music is not counted as off: the usual trouble line shows instead.",
                "Mac: the key is O, for off and for on again. It is in the All keys window (⇧⌘?), under In a running Beast Mode.",
                "It is remembered on this device: if the app is closed in the middle of the run, the music is still off when you come back.",
                "It counts for this one run. The next Beast Mode starts its music as always. The list itself is not changed.",
                "Changed: the song now has its own line, and Next song and Music off sit under it, equally wide. Before, Next song sat to the right of the song.",
                "The file format is unchanged (4): no need to update both devices at the same moment.",
            ]),
            WhatsNewGroup(title: "How it works", symbol: "questionmark.circle.fill", lines: [
                "While it runs: Music off and Music on are added. On the Mac: keys: O is added.",
                "Signs in this app: the crossed-out speaker (Music off) and the single note (Music on) are new.",
            ]),
        ]),
        WhatsNewVersion(number: "0.10", date: "16 Dec 2026", groups: [
            WhatsNewGroup(title: "Next song", symbol: "forward.fill", lines: [
                "New on the run screen: a small button Next song, to the right of the song line. It jumps to the next song of the playlist. Before, you had to open Spotify to change the song.",
                "The button is there only while the song line shows: this list's Spotify music plays, and the list is not paused.",
                "Mac: the key is M. It is in the All keys window (⇧⌘?), under In a running Beast Mode.",
                "If Spotify cannot be reached, the line Spotify did not skip to the next song shows for 6 seconds. The music plays on, and the song line comes back by itself.",
                "If you skip the last song and the music stops, the line The playlist has ended shows.",
                "Spotify is never opened for this button. The task and its clock are not touched: Skip (the task) and Next song (the music) are two different buttons with two different marks.",
            ]),
            WhatsNewGroup(title: "Run again", symbol: "arrow.clockwise", lines: [
                "New on the Archived page: a button Run again on a new day, on lists that were set for one day with a start time. Before, you could only bring such a list back with its old day, and then change the day by hand.",
                "It opens the list's page with the day already set to the next possible one at its time: today if that time is still ahead, else tomorrow. You can change the day, the time and anything else.",
                "Save brings the list back to the front page with the new day, as the last list. Cancel leaves it in Archived, unchanged.",
                "Repeating lists and lists without a start time do not have the button: for them Bring back is enough.",
                "A start in the past is never saved: if the page stood open past its time, the day moves on by itself; a day you picked yourself that is already past is refused with a plain line.",
                "With 7 lists on the front page it is refused with the usual line: archive or remove one there first.",
                "As with Bring back: its reminders are planned again and, when Show in Calendar is on, it gets its calendar event for the new day.",
                "The file format is unchanged (4): no need to update both devices at the same moment.",
            ]),
            WhatsNewGroup(title: "How it works", symbol: "questionmark.circle.fill", lines: [
                "While it runs: Next song is added. Your lists: Run again is added. On the Mac: keys: M is added.",
                "Signs in this app: two arrows forward (Next song) and the round arrow (Run again) are new.",
            ]),
        ]),
        WhatsNewVersion(number: "0.9", date: "16 Dec 2026", groups: [
            WhatsNewGroup(title: "Now playing", symbol: "headphones", lines: [
                "New on the run screen: a small line with headphones shows the song and the artist that Spotify plays, such as Iron Morning · The Invented Band. Before, the run screen did not say what was playing.",
                "It shows only while this list's own Spotify music plays. It is hidden while the list is paused, before the music has started, and after the end.",
                "It sits under the buttons, above the card with the next task. It is small and soft on purpose.",
                "A line about trouble with the music (Spotify did not start the music, and the like) always comes first: the song line never replaces it.",
                "iPhone: Spotify tells Beast Mode each new song while the two apps are linked. Spotify is never opened just for this line. The line shows only while that link is up: after the screen was dark, or when Spotify stopped answering, there is no line, and it returns only once the link is back (Beast Mode in front again while the music plays).",
                "iPhone: if you switch to other music in Spotify, the line is hidden: it shows only songs of the list's playlist.",
                "Mac: Beast Mode asks the Spotify app which song plays when the music starts, after Resume, and every 5 seconds in between, only while the list runs and is not paused.",
                "The file format is unchanged (4): no need to update both devices at the same moment.",
            ]),
            WhatsNewGroup(title: "Archive after it is done", symbol: "archivebox.fill", lines: [
                "A list set for one day (a start time, Repeat set to Never) now moves to Archived by itself when you have run it to its end. Before, it stayed on the front page until you archived or removed it.",
                "Run to its end means: the last task was ticked Done or Skipped. A run stopped with End does not move the list.",
                "A try-out run before the list's day does not move it either: only a run on its day or later.",
                "If the app is closed while the summary shows, the front page says it once more at the next start, with Undo and OK.",
                "Mac: Return on the last task no longer closes the summary by accident. Return is ignored for one second after the summary shows, and while the key is held down.",
                "Lists that repeat (Weekly or Monthly) are never moved. A list without a start time, which you start by hand, is never moved either.",
                "The summary shows one line, Moved to Archived, with a button Undo. Undo brings the list back to the front page at once.",
                "Later you can still bring it back from Archived (n) on the front page, as any archived list.",
                "As with Archive: the list's reminders stop, its calendar event is taken out, Siri cannot start it, and it no longer counts as one of the seven.",
                "The log keeps the Beast Mode you just ran.",
            ]),
            WhatsNewGroup(title: "How it works", symbol: "questionmark.circle.fill", lines: [
                "Beast Mode running: the song line is added. The end and the log: Moved to Archived is added.",
                "Signs in this app: headphones (the song that plays) is new.",
            ]),
        ]),
        WhatsNewVersion(number: "0.8", date: "16 Dec 2026", groups: [
            WhatsNewGroup(title: "Update both devices together", symbol: "arrow.triangle.2.circlepath", lines: [
                "The data file is now format 4 (before: 3). Update the iPhone and the Mac together. A device still on 0.7 shows Update this device first once a new one has saved.",
            ]),
            WhatsNewGroup(title: "Music now comes from Spotify", symbol: "music.note.list", lines: [
                "A list's music is now a Spotify playlist. Before, it was a playlist from the Music app (Apple Music). Apple Music is gone from the app.",
                "A playlist picked in 0.7 does not carry over: those lists now say Music: None. Pick the Spotify playlist once per list.",
                "New MUSIC page: in Spotify open the playlist, ••• › Share › Copy link to playlist, then press Paste in Beast Mode. Typing or pasting the link into the box works too.",
                "The page shows the playlist's name, fetched from Spotify. Without internet it says Spotify playlist; it still plays.",
                "Spotify's whole Share text works too: the link is found among the words. A short link (spotify.link) is followed to its playlist; if that fails, a line says to use Share › Copy link to playlist. A short link to a song or an album is refused.",
                "A link that is not a Spotify playlist (a song, an album, other words) shows That is not a Spotify playlist link.",
                "Done pressed before the name arrived: the name is fetched later by itself and shows on the list.",
                "Remove takes the playlist off the list (Music: None). Cancel leaves it as it was; Done keeps it.",
                "iPhone: when the list starts, Spotify opens for a moment, starts the playlist and brings you back to Beast Mode. The first time, Spotify asks once whether Beast Mode may play music.",
                "iPhone: the music starts after the opening shout, so the voice and Spotify do not get in each other's way.",
                "Mac: Beast Mode asks the Spotify app to play. The first time, the Mac asks whether Beast Mode may control Spotify.",
                "As before: the music pauses with Pause, plays on with Resume and stops at the end. Only music this list started is ever paused or played again.",
                "If Spotify is not on the device, the MUSIC page and the run screen say so in plain words.",
                "If the music did not start or did not play on, the run screen says so, with a small button Play music to try again. Play music always asks for the list's own playlist, unless its music had really started.",
                "A list paused before the music could start: the music starts when the list goes on.",
                "If the music could not be stopped at the end (Spotify out of reach, for instance after the screen was dark for long), the front page says so until you press OK.",
                "After the app was closed in the middle of a list: music that had started is still paused, played on and stopped with the list. If it had not started, a line says so, with Play music, and Spotify is left alone.",
                "Mac: after starting, Beast Mode looks whether Spotify really plays, and asks once more if not.",
                "The iPhone no longer asks to see your music library, and the Mac no longer asks to control the Music app.",
            ]),
            WhatsNewGroup(title: "Archive a list", symbol: "archivebox.fill", lines: [
                "New button Archive at the bottom of a saved list, next to Remove list. Press and hold a list on the front page: Archive is there too.",
                "An archived list is off the front page. It has no reminders, no calendar event and no Siri or Shortcuts start, and it is not one of your seven lists.",
                "A message says the list was archived, with Undo.",
                "When there are archived lists, a small button Archived (n) shows at the bottom of the front page. It opens the new Archived page.",
                "Archived page: each list with Bring back and Remove. Done closes it (Esc on the Mac).",
                "Bring back puts the list last on the front page. With Show in Calendar on, it gets its calendar event again.",
                "With 7 lists on the front page, Bring back is refused and a line says to archive or remove one first.",
                "Remove on the Archived page asks once, then removes the list for good.",
                "The log keeps every Beast Mode of an archived list.",
                "A reminder tapped for a list that was archived or removed meanwhile now says so. Before, such a tap did nothing.",
                "A list open on one device while the other archives it stays an edit; Save keeps your changes and the list stays in Archived, with a line that says so.",
                "A calendar event that could not be taken out when the list was archived is taken out later by itself.",
            ]),
            WhatsNewGroup(title: "Changed", symbol: "square.and.pencil", lines: [
                "The bottom of a saved list now has four buttons in two rows: Duplicate and Send, Archive and Remove list. Before: three in one row.",
                "At 7 lists the front page now says 7 of 7 lists. Archive or remove one to add another. Before: Remove one to add another.",
            ]),
            WhatsNewGroup(title: "How it works", symbol: "questionmark.circle.fill", lines: [
                "While it runs: the Music line is now about Spotify. Your lists and Build a list: archiving added.",
                "Signs in this app: the archive box and the music note line on the run screen are new.",
                "New pictures for Your lists and While it runs, day and night.",
            ]),
        ]),
        WhatsNewVersion(number: "0.7", date: "16 Dec 2026", groups: [
            WhatsNewGroup(title: "Update both devices together", symbol: "arrow.triangle.2.circlepath", lines: [
                "The data file is now format 3 (before: 2). Update the iPhone and the Mac together. A device still on the old version shows Update this device first once a new one has saved.",
            ]),
            WhatsNewGroup(title: "New list: five ways", symbol: "plus.circle.fill", lines: [
                "The round + on the front page now asks how the list is made. Before, it opened an empty list at once.",
                "Empty list: type the tasks yourself, as before. ⌘N on the Mac still opens an empty list.",
                "Talk it in: say the list's name and each task with its minutes, such as Make the bed, 3 minutes. The words show as you speak and a preview shows the tasks and the total. No minutes means 5. Up to 3 minutes of talking.",
                "From a photo: a handwritten or printed list becomes tasks, one per line. Minutes after a task are read, such as Make the bed 5. A first line ending in a colon is the list's name. The picture is not kept. Mac: Choose picture.",
                "Ready-made: six starter lists to change: Morning attack, Kitchen reset, Desk clear-out, Deep work warm-up, Before a trip, Evening shutdown.",
                "From PARAGON: pick from today's PARAGON actions (up to 8 shown, all ticked to begin with, at most 7 used) and get a list called PARAGON today with 5 minutes each. PARAGON is only read, never changed, and needs to have been opened once.",
                "Every way but Empty opens the list page with the tasks filled in. Nothing is saved until you press Save.",
                "A list holds 7 tasks: if more come in, the first 7 are kept and a line says how many were left out.",
            ]),
            WhatsNewGroup(title: "The list page", symbol: "square.and.pencil", lines: [
                "New card While it runs: Background sound, Music and Hard mode.",
                "Background sound: None, Rain, Drums, Ticking clock or Heartbeat, made by the app. Picking one plays 3 seconds so you can hear it.",
                "Music: pick one of your playlists, or None. It starts with the list, pauses with it and stops at the end. The iPhone asks to see your music the first time; the Mac asks to control the Music app.",
                "Hard mode: no Pause and no Skip while the list runs. End still works.",
                "Learned times: once a task has been done at least 3 times, a line under it says Takes you about 7 min, with a button USE 7 MIN.",
                "A saved list ends with three buttons: Duplicate, Send and Remove list. Before, there were Duplicate and Remove list.",
            ]),
            WhatsNewGroup(title: "The front page", symbol: "list.bullet", lines: [
                "Press and hold a list: Open, Duplicate or Send to a friend.",
                "A list in hard mode shows a lock and the word Hard on its card.",
            ]),
            WhatsNewGroup(title: "Sending a list", symbol: "paperplane.fill", lines: [
                "New page SEND LIST with the list as a picture card on top.",
                "SEND AS PICTURE sends the card, for any chat. SEND AS TEXT sends plain words. SEND FOR BEAST MODE sends a small file: a friend who has Beast Mode taps it and the list opens on their list page, to save.",
                "A list you receive is never saved by itself. The app itself cannot be sent: it is on your TestFlight only.",
            ]),
            WhatsNewGroup(title: "While a list runs", symbol: "waveform", lines: [
                "Background sound plays under your own music, goes quiet while the voice speaks, pauses with Pause, stops at the end and goes on with the screen dark.",
                "Voice commands: say Beast, done, Beast, skip, Beast, one more minute, Beast, pause or Beast, continue. The word Beast must come first. A soft low note answers. A line on the run screen shows it is listening.",
                "The microphone is on only while a list runs and goes off at the end. The words are worked out on the device. With the screen dark it listens only while a background sound plays.",
                "In hard mode there is no skip and no pause by voice either.",
                "Call-outs: the voice says Halfway (tasks of 4 minutes or more) and One minute left (tasks of 3 minutes or more). With the screen dark only while a background sound plays.",
                "The beast pops up top right for about 2 seconds, and taps go through it: NICE. after the 1st, 4th, 7th Done; STILL THERE? after a 2-minute pause; BEAST! when the list is done; LET'S GO. once a day when the app opens.",
                "Siri and Shortcuts: say Start Morning attack in Beast Mode. Shortcuts has the action Start a list. For the iPhone Action button: Settings › Action Button › Shortcut › Beast Mode › Start a list.",
            ]),
            WhatsNewGroup(title: "After a run", symbol: "camera.fill", lines: [
                "New: ADD PROOF PHOTO on the summary (Mac: ADD PROOF PICTURE). The photo shows on the summary and in the log; tap it to see it big. Retake and Remove photo (Mac: Other picture and Remove picture).",
                "A log row with a photo shows a camera and the word Photo.",
                "The photo is kept in the app's iCloud folder, not in the safety copies. Removing a run from the log removes its photo too.",
                "A list run in hard mode shows a lock and HARD MODE on the run screen, the summary and the log.",
            ]),
            WhatsNewGroup(title: "Settings", symbol: "gearshape.fill", lines: [
                "Voice › Your shouts: add, change or remove a shout (up to 30). Hear says it out loud. Take the first seven back brings the original seven. With none left, only the task's name is said. The shouts sync to your other device.",
                "New card Volume with three sliders, each with its figure (0 to 100 %, Off at 0): Voice (shouts and call-outs), Tones (beeps and happy tones) and Background sound. Your own music is set with the volume buttons.",
                "New switches: Call-outs, Voice commands and The beast pops up. All three are on from the start.",
            ]),
            WhatsNewGroup(title: "How it works", symbol: "questionmark.circle.fill", lines: [
                "New parts for everything above, and new signs: the lock with Hard, the blue tick circle, the camera with Photo, and the microphone line.",
            ]),
        ]),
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
