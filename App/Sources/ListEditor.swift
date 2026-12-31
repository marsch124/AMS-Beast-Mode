import SwiftUI
import BeastCore

/// One list: its name and colour, up to seven tasks with minutes, when it starts, how it repeats,
/// its reminders and its calendar switch. Cancel and Save on top; Start at the bottom.
struct ListEditor: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var runs: RunCenter
    @Environment(\.dismiss) private var dismiss
    @State private var draft: BeastList
    @State private var problem: String?
    @State private var dragging: UUID?
    @State private var askRemove = false
    @State private var showSend = false
    @FocusState private var focus: UUID?
    enum RepeatMode { case never, weekly, monthly }
    @State private var mode: RepeatMode
    @State private var byWeekday: Bool
    let isNew: Bool
    /// 0.10: opened by Run again on the Archived page — an archived one-off as a draft with a new day. Save brings
    /// it back to the front page; Cancel leaves it archived, untouched.
    let runAgain: Bool
    /// The day was picked by hand on this page (then Save never moves it by itself).
    @State private var dayPicked = false

    init(list: BeastList, isNew: Bool, runAgain: Bool = false) {
        self.runAgain = runAgain
        _draft = State(initialValue: list)
        _mode = State(initialValue: list.isMonthly ? .monthly : (list.weekdays.isEmpty ? .never : .weekly))
        _byWeekday = State(initialValue: list.monthDay == nil && list.monthWeek != nil)
        self.isNew = isNew
    }

    private var paint: Paint { Paint.of(draft.paint) }
    private var c: Calendar { Schedule.calendar() }
    static let minuteChoices = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 15, 20, 25, 30, 40, 45, 50, 60, 75, 90, 120]

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ReminderWaitsLine()
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    if runAgain {
                        Label("Pick its day and time. Save brings the list back from Archived; Cancel leaves it there.", systemImage: "arrow.clockwise")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Look.text).fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading).beastCard(pad: 8).accessibilityIdentifier("runAgainHint")
                    }
                    nameCard
                    tasksCard
                    timeCard
                    switchesCard
                    extrasCard
                    if let problem { Text(problem).font(.subheadline.weight(.bold)).foregroundStyle(Look.maroon).accessibilityIdentifier("editorProblem") }
                    if !runAgain {   // Run again only sets the day: it starts from the front page, and is not archived or removed from here
                        Button { saveAndStart() } label: { Label("START BEAST MODE", systemImage: "flame.fill") }
                            .buttonStyle(SlabButton(Paint.of(0), size: 22, height: 46)).accessibilityIdentifier("startFromEditor")
                        if !isNew { lowerButtons }
                    }
                }.padding(8)
            }
            .defaultScrollAnchor(RunMode.isUITest && RunMode.has("bottom") ? .bottom : .top)   // pictures: "-bottom" shows the lower half
        }
        .background(Look.page.ignoresSafeArea())
        #if os(macOS)
        .frame(width: 480, height: 700)
        #endif
        .sheet(isPresented: $showSend) { SendListView(list: draft) }
        .holdsReminders()
        .confirmationDialog("Remove \(draft.name)?", isPresented: $askRemove, titleVisibility: .visible) {
            Button("Remove list", role: .destructive) { removeList() }
            Button("Cancel", role: .cancel) {}
        } message: { Text("The list and its reminders go. Beast Modes you already ran stay in the log.") }
    }

    private var topBar: some View {
        HStack {
            Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("editorCancel")
            Spacer()
            Text(runAgain ? "RUN AGAIN" : (isNew ? "NEW LIST" : "EDIT LIST")).font(.headline.weight(.heavy)).foregroundStyle(Look.blue)   // blue, as the app icon (0.6)
                .accessibilityIdentifier("editorTitle")
            Spacer()
            Button("Save") { if save() { dismiss() } }.fontWeight(.heavy).keyboardShortcut("s").accessibilityIdentifier("editorSave")
        }
        .buttonStyle(.plain).foregroundStyle(Look.rust).font(.body.weight(.semibold))
        .padding(.horizontal, 12).padding(.vertical, 10)
    }

    private var nameCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Name").font(.subheadline.weight(.heavy)).foregroundStyle(Paint.of(draft.paint).ink)
            TextField("e.g. Morning attack", text: $draft.name)
                .font(Look.heavy(28)).foregroundStyle(Look.text).textFieldStyle(.seen)
                .background(Look.page, in: RoundedRectangle(cornerRadius: 7))   // readable on every list colour
                .frame(minHeight: 36)   // the Mac field sometimes measured itself half as tall and cut the name
                .accessibilityIdentifier("listName")
            HStack(spacing: 6) {
                ForEach(Paint.all) { p in
                    Button { draft.paint = p.id } label: {
                        RoundedRectangle(cornerRadius: 7).fill(p.fill).frame(height: 32)
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(Paint.of(draft.paint).ink.opacity(0.7), lineWidth: 2))
                            .overlay { if draft.paint == p.id { Image(systemName: "checkmark").font(.system(size: 18, weight: .black)).foregroundStyle(p.ink) } }
                    }.buttonStyle(.plain).accessibilityLabel(p.name + (draft.paint == p.id ? ", chosen" : "")).accessibilityIdentifier("paint-\(p.id)")
                }
            }
        }.beastCard(Paint.of(draft.paint).fill)   // the panel takes the list's own colour
    }

    private var tasksCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Tasks").beastHeading(Look.orange)
                Spacer()
                Text("\(draft.totalMinutes) min").font(Look.heavy(26)).foregroundStyle(Look.text).accessibilityIdentifier("totalMinutes")
            }
            ForEach(Array(draft.tasks.enumerated()), id: \.element.id) { i, task in
                taskRow(i, task)
                    .movable(task.id, dragging: $dragging, order: draft.tasks.map(\.id)) { from, to in
                        draft.tasks.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
                    }
                // 0.7: what the app learned about this task's real time (nothing until it has run three times).
                LearnedHint(list: draft, task: task) { m in
                    if let at = draft.tasks.firstIndex(where: { $0.id == task.id }) { draft.tasks[at].minutes = m }
                }
            }
            if draft.tasks.count < Limits.maxTasks {
                Button { let t = BeastTask(); draft.tasks.append(t); focus = t.id } label: {
                    Label("ADD TASK · \(draft.tasks.count) OF \(Limits.maxTasks)", systemImage: "plus.circle.fill")
                        .frame(maxWidth: .infinity)
                }.buttonStyle(SlabButton(Paint.of(2), size: 22, height: 52)).accessibilityIdentifier("addTask")   // 0.6: a full-width moss block, was a small green line
                    .padding(.top, 4)
            } else {
                Text("7 of 7 tasks. A Beast Mode is short on purpose.").font(.footnote.weight(.semibold)).foregroundStyle(Look.soft)
            }
        }.beastCard()
    }

    private func taskRow(_ i: Int, _ task: BeastTask) -> some View {
        let p = Paint.of(i)
        return HStack(spacing: 6) {
            Image(systemName: "line.3.horizontal").font(.system(size: 16, weight: .bold)).foregroundStyle(Look.soft).frame(width: 18, height: 34)
                .contentShape(Rectangle()).accessibilityLabel("Drag to move")
            Text("\(i + 1)").font(Look.heavy(20)).foregroundStyle(p.ink).frame(width: 30, height: 34).background(p.fill, in: RoundedRectangle(cornerRadius: 7))
            TextField("What to do", text: taskValue(task.id, \.name, "")).textFieldStyle(.seen).font(.body.weight(.semibold)).foregroundStyle(Look.text)
                .focused($focus, equals: task.id).submitLabel(.next)
                .onSubmit { if i + 1 < draft.tasks.count { focus = draft.tasks[i + 1].id } }
                .accessibilityIdentifier("taskName-\(i)")
            Menu {
                Picker("Minutes", selection: taskValue(task.id, \.minutes, task.minutes)) {
                    ForEach(Self.minuteChoices, id: \.self) { m in Text("\(m) min").tag(m) }
                }.pickerStyle(.inline)
                // The cross is gone (0.6): removing a task lives in this menu, and in the row's long-press menu.
                Button("Remove task", systemImage: "trash", role: .destructive) { removeTask(task.id) }
                    .accessibilityIdentifier("removeTask-\(i)")
            } label: {
                Text("\(task.minutes) min").font(.subheadline.weight(.heavy)).monospacedDigit().foregroundStyle(Look.ivory)
                    .padding(.horizontal, 8).frame(minWidth: 62, minHeight: 30).background(Look.rust, in: RoundedRectangle(cornerRadius: 7))
            }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
            .accessibilityIdentifier("taskMinutes-\(i)")
        }
        .padding(.horizontal, 4).padding(.vertical, 2)
        .background(Look.field, in: RoundedRectangle(cornerRadius: 8))
        .contextMenu { Button("Remove task", systemImage: "trash", role: .destructive) { removeTask(task.id) } }
    }

    private func removeTask(_ id: UUID) {
        if focus == id { focus = nil }
        draft.tasks.removeAll { $0.id == id }
    }

    /// A task's value found by the task's id, never by its place: a row that was just removed must not be read.
    private func taskValue<V>(_ id: UUID, _ path: WritableKeyPath<BeastTask, V>, _ gone: V) -> Binding<V> {
        Binding(get: { draft.tasks.first { $0.id == id }?[keyPath: path] ?? gone },
                set: { v in if let i = draft.tasks.firstIndex(where: { $0.id == id }) { draft.tasks[i][keyPath: path] = v } })
    }

    private var hasTime: Binding<Bool> {
        Binding(get: { draft.startMinute != nil }, set: { on in
            // Screen tests: 23:59, so the list's one day is today at any hour (07:00 would be tomorrow after 7).
            draft.startMinute = on ? (draft.startMinute ?? (RunMode.isUITest ? 23 * 60 + 59 : 7 * 60)) : nil
            if !on { draft.inCalendar = false }
        })
    }
    private var time: Binding<Date> {
        Binding(get: { c.date(bySettingHour: (draft.startMinute ?? 420) / 60, minute: (draft.startMinute ?? 420) % 60, second: 0, of: Date()) ?? Date() },
                set: { d in draft.startMinute = c.component(.hour, from: d) * 60 + c.component(.minute, from: d) })
    }
    private var day: Binding<Date> {
        Binding(get: { draft.day.flatMap { Schedule.date(day: $0, c) } ?? Date() }, set: { draft.day = Schedule.dayString($0, c); dayPicked = true })
    }

    private var timeCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                IconSquare(symbol: "alarm.fill", fill: Look.orange, ink: Look.soot)
                Toggle(isOn: hasTime) { Text("Start time").font(.body.weight(.bold)).foregroundStyle(Look.text).frame(maxWidth: .infinity, alignment: .leading) }.tint(Look.orange).toggleStyle(.switch)
                    .accessibilityIdentifier("hasTime")
            }
            if let m = draft.startMinute {
                HStack {
                    Text("Starts \(Schedule.clock(m)) · ends \(Schedule.clock((m + draft.totalMinutes) % 1440))")
                        .font(.subheadline.weight(.heavy)).foregroundStyle(Look.text).accessibilityIdentifier("startsEnds")
                    Spacer()
                    DatePicker("Starts", selection: time, displayedComponents: .hourAndMinute).labelsHidden().accessibilityIdentifier("startTime")
                }
            }
            Divider()
            HStack(spacing: 8) {
                IconSquare(symbol: "repeat", fill: Look.moss)
                Text("Repeat").font(.body.weight(.bold)).foregroundStyle(Look.text)
                Spacer()
                Text(Schedule.repeatText(shaped(draft))).font(.footnote.weight(.bold)).foregroundStyle(Look.moss).accessibilityIdentifier("repeatText")
            }
            Picker("Repeat", selection: $mode) {
                Text("Never").tag(RepeatMode.never); Text("Weekly").tag(RepeatMode.weekly); Text("Monthly").tag(RepeatMode.monthly)
            }.pickerStyle(.segmented).labelsHidden().accessibilityIdentifier("repeatMode")
            if mode == .weekly { weeklyRows }
            if mode == .monthly { monthlyRows }
            if mode == .never, draft.startMinute != nil {
                HStack {
                    Text("On one day").font(.subheadline.weight(.bold)).foregroundStyle(Look.text)
                    Spacer()
                    DatePicker("Day", selection: day, displayedComponents: .date).labelsHidden().accessibilityIdentifier("oneDay")
                }
            }
        }.beastCard()
    }

    /// The draft as Save would keep it for the chosen way of repeating (the other way's picks are left out).
    private func shaped(_ list: BeastList) -> BeastList {
        var l = list
        if mode != .weekly { l.weekdays = []; l.everyWeeks = 1; l.weekAnchor = nil }
        if mode != .monthly { l.monthDay = nil; l.monthWeek = nil; l.monthWeekday = nil }
        else if byWeekday { l.monthDay = nil; l.monthWeek = l.monthWeek ?? 1; l.monthWeekday = l.monthWeekday ?? 1 }
        else { l.monthWeek = nil; l.monthWeekday = nil; l.monthDay = l.monthDay ?? 1 }
        return l
    }

    private func pickMenu<V: Hashable>(_ title: String, _ value: Binding<V>, _ choices: [(V, String)], id: String) -> some View {
        Menu {
            Picker(title, selection: value) { ForEach(choices, id: \.0) { c in Text(c.1).tag(c.0) } }.pickerStyle(.inline)
        } label: {
            Text(choices.first { $0.0 == value.wrappedValue }?.1 ?? title).font(.subheadline.weight(.heavy)).foregroundStyle(Paint.of(2).ink)
                .padding(.horizontal, 10).frame(minHeight: 32).background(Paint.of(2).fill, in: RoundedRectangle(cornerRadius: 7))
        }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().accessibilityIdentifier(id)
    }

    @ViewBuilder private var monthlyRows: some View {
        Picker("Monthly on", selection: $byWeekday) {
            Text("On a date").tag(false); Text("On a weekday").tag(true)
        }.pickerStyle(.segmented).labelsHidden().accessibilityIdentifier("monthlyKind")
        HStack(spacing: 6) {
            Text("Every month on the").font(.subheadline.weight(.bold)).foregroundStyle(Look.text)
            Spacer()
            if byWeekday {
                pickMenu("Which", Binding(get: { draft.monthWeek ?? 1 }, set: { draft.monthWeek = $0 }),
                         (1...5).map { ($0, Schedule.weekNames[$0 - 1]) }, id: "monthWeek")
                pickMenu("Weekday", Binding(get: { draft.monthWeekday ?? 1 }, set: { draft.monthWeekday = $0 }),
                         (1...7).map { ($0, Schedule.fullDayNames[$0 - 1]) }, id: "monthWeekday")
            } else {
                pickMenu("Day", Binding(get: { draft.monthDay ?? 1 }, set: { draft.monthDay = $0 }),
                         (1...31).map { ($0, Schedule.ordinal($0)) } + [(32, "Last day")], id: "monthDay")
            }
        }
        if !byWeekday, (29...31).contains(draft.monthDay ?? 1) {
            Text("In a shorter month it is the last day.").font(.caption).foregroundStyle(Look.soft)
        }
    }

    @ViewBuilder private var weeklyRows: some View {
            HStack(spacing: 4) {
                ForEach(1...7, id: \.self) { d in
                    let on = draft.weekdays.contains(d)
                    Button {
                        if on { draft.weekdays.removeAll { $0 == d } } else { draft.weekdays.append(d); draft.weekdays.sort() }
                    } label: {
                        Text(Schedule.dayNames[d - 1]).font(.subheadline.weight(.heavy)).frame(maxWidth: .infinity, minHeight: 32)
                            .foregroundStyle(on ? Paint.of(2).ink : Look.soft)
                            .background(on ? Paint.of(2).fill : Look.field, in: RoundedRectangle(cornerRadius: 7))
                    }.buttonStyle(.plain).accessibilityIdentifier("day-\(d)").accessibilityValue(on ? "on" : "off")
                }
            }
            Picker("Every", selection: $draft.everyWeeks) {
                Text("Every week").tag(1); Text("2nd week").tag(2); Text("3rd week").tag(3); Text("4th week").tag(4)
            }.pickerStyle(.segmented).labelsHidden().accessibilityIdentifier("everyWeeks")
    }

    private var inCalendar: Binding<Bool> {
        Binding(get: { draft.inCalendar }, set: { on in
            draft.inCalendar = on
            // A calendar event needs a time: switching this on sets 07:00 when there is none.
            if on, draft.startMinute == nil { draft.startMinute = 7 * 60 }
        })
    }

    private var switchesCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                IconSquare(symbol: "bell.fill", fill: Look.ochre, ink: Look.soot)
                Toggle(isOn: $draft.reminders) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Reminders").font(.body.weight(.bold)).foregroundStyle(Look.text)
                        Text(draft.startMinute == nil ? "Needs a start time." : "10 minutes before, and at start time.").font(.caption).foregroundStyle(Look.soft)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.tint(Look.ochre).toggleStyle(.switch).accessibilityIdentifier("reminders")
            }
            Divider()
            HStack(spacing: 8) {
                IconSquare(symbol: "calendar", fill: Paint.of(5).fill, ink: Paint.of(5).ink)
                Toggle(isOn: inCalendar) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Show in Calendar").font(.body.weight(.bold)).foregroundStyle(Look.text)
                        Text("One event for this list, kept in step. Off = only the app reminds you.").font(.caption).foregroundStyle(Look.soft)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.tint(Paint.of(5).fill).toggleStyle(.switch).accessibilityIdentifier("inCalendar")
            }
        }.beastCard()
    }

    /// 0.7: what goes on while the list runs — its background sound, its music, hard mode.
    private var extrasCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("While it runs").beastHeading(Look.blue)
            HStack(spacing: 8) {
                IconSquare(symbol: "waveform", fill: Look.blue, ink: Look.ivory)
                Text("Background sound").font(.body.weight(.bold)).foregroundStyle(Look.text)
                Spacer()
                pickMenu("Sound", $draft.sound, BackSound.allCases.map { ($0.rawValue, $0.title) }, id: "listSound")
            }
            Divider()
            PlaylistRow(playlist: $draft.playlist, name: $draft.playlistName)
            Divider()
            HStack(spacing: 8) {
                IconSquare(symbol: "lock.fill", fill: Look.maroon, ink: Look.ivory)
                Toggle(isOn: $draft.hard) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Hard mode").font(.body.weight(.bold)).foregroundStyle(Look.text)
                        Text("No Pause and no Skip while it runs. End still works.").font(.caption).foregroundStyle(Look.soft)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.tint(Look.maroon).toggleStyle(.switch).accessibilityIdentifier("hardMode")
            }
        }.beastCard()
        // 0.7: a 3-second taste of the sound just picked; it stops when the page closes.
        .onChange(of: draft.sound) { _, picked in BackgroundSound.shared.preview(BackSound.of(picked)) }
        .onDisappear { BackgroundSound.shared.stopPreview() }
    }

    /// 0.8: two rows of two (Archive is new) — four words in one row were too tight on the iPhone.
    private var lowerButtons: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                Button { duplicate() } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
                    .buttonStyle(SlabButton(Paint.of(5), size: 17, height: 36)).accessibilityIdentifier("duplicateList")
                Button { showSend = true } label: { Label("Send", systemImage: "paperplane.fill") }
                    .buttonStyle(SlabButton(Paint.of(1), size: 17, height: 36)).accessibilityIdentifier("sendList")
            }
            HStack(spacing: 6) {
                Button { archiveList() } label: { Label("Archive", systemImage: "archivebox.fill") }
                    .buttonStyle(SlabButton(Paint.of(3), size: 17, height: 36)).accessibilityIdentifier("archiveList")
                Button { askRemove = true } label: { Label("Remove list", systemImage: "trash.fill") }
                    .buttonStyle(SlabButton(Paint.of(4), size: 17, height: 36)).accessibilityIdentifier("removeList")
            }
        }
    }

    // MARK: Doing

    /// Tidies the list and saves it. False (with a line on screen) when something is missing.
    @discardableResult private func save() -> Bool {
        var list = draft
        list.name = list.name.trimmingCharacters(in: .whitespacesAndNewlines)
        list.tasks = list.tasks.compactMap { t in
            var t = t
            t.name = t.name.trimmingCharacters(in: .whitespacesAndNewlines)
            t.minutes = min(max(t.minutes, 1), Limits.maxMinutes)
            return t.name.isEmpty ? nil : t
        }
        list.tasks = Array(list.tasks.prefix(Limits.maxTasks))
        guard !list.name.isEmpty else { problem = "Give the list a name."; return false }
        guard !list.tasks.isEmpty else { problem = "Add at least one task with a name."; return false }
        list = shaped(list)
        if mode == .weekly, list.weekdays.isEmpty { problem = "Pick at least one weekday, or set Repeat to Never."; return false }
        list.everyWeeks = min(max(list.everyWeeks, 1), Limits.maxEveryWeeks)
        if list.isMonthly { list.day = nil }
        else if list.repeats { if list.weekAnchor == nil { list.weekAnchor = Schedule.dayString(Date(), c) }; list.day = nil }
        else {
            list.everyWeeks = 1; list.weekAnchor = nil
            // One day, no day picked: today, or tomorrow when that time has passed.
            if let m = list.startMinute, list.day == nil { list.day = ArchiveRule.nextDay(minute: m, now: Date(), c) }
        }
        if list.startMinute == nil { list.inCalendar = false; list.day = nil }
        // 0.8: as the list is stored now. Archived on another device while it was open here: it stays archived
        // (the changes are kept with it). A playlist name fetched meanwhile is not thrown away.
        let stored = store.data.lists.first { $0.id == list.id && !$0.isRemoved }
        if runAgain {
            // 0.10: Save brings it back. Removed on another device meanwhile: it stays gone.
            guard let stored else { problem = "This list was removed on another device."; return false }
            guard !store.needsUpdate else { problem = "Update this device first."; return false }
            // A one-day list must start ahead (the page may have stood open past its time): a day not picked by
            // hand moves on by itself; a picked one is refused with a plain line.
            if !list.repeats, let m = list.startMinute, let d = list.day, (Schedule.date(day: d, minute: m, c) ?? .distantPast) <= Date() {
                guard !dayPicked else { problem = "That day and time are already past. Pick a later day or time."; return false }
                list.day = ArchiveRule.nextDay(minute: m, now: Date(), c)
            }
            list.archivedAt = nil; list.calendarEventID = stored.calendarEventID
            // Last on the front page — or where it already is, when another device brought it back meanwhile.
            list.order = stored.isArchived ? (store.data.liveLists.map(\.order).max() ?? -1) + 1 : stored.order
        } else if let stored, stored.isArchived { list.archivedAt = stored.archivedAt; list.calendarEventID = stored.calendarEventID }
        if let stored, list.playlistName.isEmpty, stored.playlist == list.playlist { list.playlistName = stored.playlistName }
        if !list.playlist.isEmpty, list.playlistName.isEmpty, let known = PlaylistNames.name(of: list.playlist) { list.playlistName = known }
        draft = list
        if runAgain { store.toast = nil }   // an older line must not pass for this save's warning
        guard store.save(list) else { problem = "7 of 7 lists. Archive or remove one to add another."; return false }
        problem = nil
        if runAgain {
            // A warning the save itself just raised (changed on another device meanwhile) is kept, not replaced.
            let warned = store.toast?.text ?? ""
            let back = "\(list.name) is back."
            store.say(warned.hasPrefix("This was changed on another device") ? "\(warned) \(back)" : back)
        }
        store.fillPlaylistNames()
        if list.isArchived {
            store.say("\(list.name) was archived on another device. Your changes are saved; it stays in Archived.")
            store.tidyArchivedCalendar()
            return true
        }
        if list.reminders, list.startMinute != nil {
            let store = store, runs = runs
            Task { @MainActor in
                let allowed = await Reminders.shared.ask()
                if !allowed, !store.isTestRun { store.say("Reminders are not allowed for Beast Mode, so this list cannot call you. Allow them in the system's Settings.") }
                runs.replan()
            }
        }
        syncCalendar(list)
        return true
    }

    /// Puts the list in the calendar, moves its event, or takes it out — and says so when that did not work.
    private func syncCalendar(_ list: BeastList) {
        guard list.inCalendar || list.calendarEventID != nil else { return }
        let store = store
        Task { @MainActor in
            let result = await CalendarSync.apply(list)
            // The list as it stands NOW — it may have been archived in the moment the calendar took (0.8): then
            // the event's name is kept with the archived list and the event is taken out again at once.
            guard var now = store.data.lists.first(where: { $0.id == list.id && !$0.isRemoved }) else { return }
            if result.eventID != now.calendarEventID { now.calendarEventID = result.eventID; store.save(now) }
            if now.isArchived { store.tidyArchivedCalendar(); return }
            if let p = result.problem { store.say(p) } else if list.inCalendar { store.say("\(list.name) is in your calendar.") }
        }
    }

    private func saveAndStart() {
        guard save() else { return }
        let list = draft
        dismiss()
        if !list.isArchived { runs.start(list) }   // an archived list never starts (the message says it is archived)
    }

    private func duplicate() {
        guard store.lists.count < Limits.maxLists else { problem = "7 of 7 lists. Archive or remove one to add another."; return }
        guard save() else { return }
        if draft.isArchived { dismiss(); return }   // archived on another device meanwhile: saved there, no copy
        guard store.duplicate(draft) != nil else { return }
        dismiss()
    }

    /// 0.8: the list as it is saved goes to the archive (what was typed here and not saved is dropped, as with Cancel).
    private func archiveList() {
        store.archive(draft)
        dismiss()
    }

    private func removeList() {
        let list = draft
        let store = store
        store.remove(list)
        store.say("\(list.name) removed.") {
            // Undo: the calendar event went with the list, so the list comes back without it and gets a new one.
            var back = list
            back.calendarEventID = nil
            guard store.save(back), back.inCalendar else { return }
            Task { @MainActor in
                let result = await CalendarSync.apply(back)
                if var now = store.lists.first(where: { $0.id == back.id }) {
                    now.calendarEventID = result.eventID
                    if result.eventID == nil { now.inCalendar = false }
                    store.save(now)
                }
                if let p = result.problem { store.say(p) }
            }
        }
        if list.calendarEventID != nil { Task { @MainActor in if let p = await CalendarSync.remove(list) { store.say(p) } } }
        dismiss()
    }
}
