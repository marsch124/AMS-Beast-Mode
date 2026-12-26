import SwiftUI
import BeastCore

/// The front page: up to seven lists, each in its own colour, the next Beast Mode on top.
struct ListsPage: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var runs: RunCenter
    @State private var editing: BeastList?
    @State private var showSettings = false
    @State private var showHistory = false
    @State private var showGuide = false
    @State private var showNews = false
    @State private var dragging: UUID?
    @State private var choosing = false
    @State private var sending: BeastList?
    @State private var showArchived = false
    @ObservedObject private var music = Music.shared

    private var lists: [BeastList] { store.lists }
    private var full: Bool { lists.count >= Limits.maxLists }

    private var pageOpen: Bool {
        editing != nil || choosing || sending != nil || showSettings || showHistory || showGuide || showNews || showArchived
    }
    /// A tapped reminder: its list opens, at once or as soon as the page now open is closed. Never lost, and nothing typed is thrown away.
    private func openFromReminder(_ id: UUID) {
        if editing?.id == id { return }
        runs.whenPageCloses {
            if let list = store.lists.first(where: { $0.id == id }) { editing = list }
            else { store.say(store.whyNotThere(id)) }   // 0.8: a reminder of a list archived or removed meanwhile says so
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                header
                if let line = music.leftOver { musicCard(line) }
                if let id = runs.archiveNote, let list = store.archived.first(where: { $0.id == id }) {
                    // Brought back or removed meanwhile (here or on another device): the note is over for good.
                    archiveNoteCard(list).onDisappear { if !store.archived.contains(where: { $0.id == id }) { runs.archiveNote = nil } }
                }
                if let r = runs.run { runningCard(r) }
                if lists.isEmpty { emptyCard } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 6)], spacing: 6) {
                        ForEach(lists) { list in
                            ListCard(list: list, open: { editing = list }, start: { runs.start(list) },
                                     duplicate: { store.duplicate(list) }, send: { sending = list },
                                     archive: { store.archive(list) })
                                .movable(list.id, dragging: $dragging, order: lists.map(\.id)) { from, to in
                                    var ids = lists.map(\.id)
                                    ids.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
                                    store.reorder(ids)
                                }
                        }
                    }
                }
                footer
            }
            .padding(8)
            .frame(maxWidth: 1000)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { settingsButton }
        .background(Look.page.ignoresSafeArea())
        .sheet(item: $editing) { list in
            // An edit stays an edit when another device archives the list meanwhile (0.8): new = no such list at all.
            ListEditor(list: list, isNew: !store.data.lists.contains { $0.id == list.id && !$0.isRemoved })
        }
        .sheet(isPresented: $choosing) {
            NewListChooser { draft in
                // A draft that arrives after the chooser was cancelled or swiped away is dropped.
                guard choosing else { return }
                // The chooser closes first; the list page opens right after (two sheets cannot swap in one step).
                choosing = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { newList(from: draft) }
            }
        }
        .sheet(item: $sending) { list in SendListView(list: list) }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showHistory) { HistoryView() }
        .sheet(isPresented: $showGuide) { GuideView() }
        .sheet(isPresented: $showNews) { WhatsNewView() }
        .sheet(isPresented: $showArchived) { ArchivedPage() }
        .onReceive(NotificationCenter.default.publisher(for: .beastShowGuide)) { _ in showGuide = true }
        .onAppear {
            // Tests and pictures: "-open:list" (the first list), "-open:new", "-open:settings", "-open:log", "-open:guide", "-open:news".
            switch RunMode.openKey {
            case "list": editing = store.lists.first
            case "monthly": editing = store.lists.first { $0.isMonthly }
            case "new": newList()
            case "chooser": choosing = true
            case "settings": showSettings = true
            case "log": showHistory = true
            case "guide": showGuide = true
            case "news": showNews = true
            case "send": sending = store.lists.first
            case "archived": showArchived = true
            default: break
            }
            openArrived()
        }
        // Never while a list is open: that would throw away what is being typed.
        .onReceive(NotificationCenter.default.publisher(for: .beastNewList)) { _ in if editing == nil { newList() } }
        .onReceive(NotificationCenter.default.publisher(for: .beastShowSettings)) { _ in showSettings = true }
        .onReceive(NotificationCenter.default.publisher(for: .beastDraftArrived)) { _ in openArrived() }
        .onReceive(NotificationCenter.default.publisher(for: .beastOpenList)) { note in
            if let id = note.object as? UUID { openFromReminder(id) }
        }
        .onChange(of: pageOpen, initial: true) { _, open in runs.pageOpen = open }
        // Never the list page or the new-list chooser: something may be typed there.
        .onReceive(NotificationCenter.default.publisher(for: .beastClosePages)) { _ in
            sending = nil; showSettings = false; showHistory = false; showGuide = false; showNews = false; showArchived = false
        }
    }

    /// The mark and the name, centred on the app's own colour.
    private var header: some View {
        HStack(spacing: 8) {
            BeastMarkView(color: Look.ivory).frame(width: 38, height: 38)
            Text("BEAST MODE").font(Look.heavy(34)).foregroundStyle(Look.ivory).lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
        .beastCard(Color(red: 0x30/255, green: 0x53/255, blue: 0x7E/255), pad: 8)   // blue, as the app icon (0.4)
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }

    /// Settings sits down at the right, always in reach. (The log is in Settings.)
    /// Bottom row (0.4): a round + for a new list in the middle, the cog at the right.
    private var settingsButton: some View {
        VStack(spacing: 6) {
        // 0.6: the next start sits down here, above the + (the owner's wish), so the lists start right under the header.
        TimelineView(.periodic(from: .now, by: 30)) { t in nextCard(now: t.date) }
        ZStack {
            if !full {
                Button { choosing = true } label: {
                    Image(systemName: "plus").font(.system(size: 30, weight: .black)).foregroundStyle(Look.ivory)
                        .frame(width: 60, height: 60).background(Paint.of(4).fill, in: Circle())
                }.buttonStyle(.plain).accessibilityLabel("New list").accessibilityIdentifier("newList")
            }
            cogButton.frame(maxWidth: .infinity, alignment: .trailing)
        }
        }.padding(.horizontal, 8).padding(.bottom, 6).background(Look.page)
    }

    private var cogButton: some View {
        Button { showSettings = true } label: {
            Image(systemName: "gearshape.fill").font(.system(size: 30, weight: .bold))
                .frame(width: 46, height: 46).foregroundStyle(Look.fur).contentShape(Rectangle())   // the cog alone, no grey block (0.4)
        }.buttonStyle(.plain).accessibilityLabel("Settings").accessibilityIdentifier("openSettings")
    }

    /// 0.9: the app was closed on the summary that said "Moved to Archived": said once more here, with Undo.
    private func archiveNoteCard(_ list: BeastList) -> some View {
        HStack(spacing: 8) {
            IconSquare(symbol: "archivebox.fill", fill: Paint.of(3).fill, ink: Paint.of(3).ink)
            Text("\(list.name.isEmpty ? "A list" : list.name) moved to Archived after its run.").font(.subheadline.weight(.semibold)).foregroundStyle(Look.text)
                .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("archiveNote")
            Button { runs.undoArchiveNote() } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
                .buttonStyle(SlabButton(Paint.of(2), size: 15, height: 30)).fixedSize().accessibilityIdentifier("archiveNoteUndo")
            Button("OK") { runs.archiveNote = nil }
                .buttonStyle(SlabButton(Paint.of(5), size: 15, height: 30)).fixedSize().accessibilityIdentifier("archiveNoteOK")
        }.beastCard()
    }

    /// 0.8: the music could not be stopped when a list ended (Spotify was out of reach): it stays here until OK.
    private func musicCard(_ line: String) -> some View {
        HStack(spacing: 8) {
            IconSquare(symbol: "music.note.list", fill: Paint.of(6).fill, ink: Paint.of(6).ink)
            Text(line).font(.subheadline.weight(.semibold)).foregroundStyle(Look.text)
                .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("musicLeftOver")
            Button("OK") { music.leftOver = nil }
                .buttonStyle(SlabButton(Paint.of(5), size: 15, height: 30)).fixedSize().accessibilityIdentifier("musicLeftOverOK")
        }.beastCard()
    }

    private func runningCard(_ r: ActiveRun) -> some View {
        let paint = Paint.of(r.paint)
        return Button { runs.showing = true } label: {
            HStack(spacing: 8) {
                IconSquare(symbol: "flame.fill", fill: paint.deep, ink: paint.ink)
                VStack(alignment: .leading, spacing: 0) {
                    Text("RUNNING NOW").beastHeading(paint.ink)
                    Text("\(r.listName) · task \(min(r.index + 1, r.steps.count)) of \(r.steps.count)").font(.subheadline.weight(.bold)).foregroundStyle(paint.ink)
                }
                Spacer()
                Text("Back to it").font(.subheadline.weight(.heavy)).foregroundStyle(paint.ink)
                Image(systemName: "chevron.right").font(.subheadline.weight(.heavy)).foregroundStyle(paint.ink)
            }.beastCard(paint.fill)
        }.buttonStyle(.plain).accessibilityIdentifier("backToRun")
    }

    @ViewBuilder private func nextCard(now: Date) -> some View {
        let c = Schedule.calendar()
        let coming = lists.compactMap { l in Schedule.nextStart(l, after: now, c).map { (l, $0) } }.min { $0.1 < $1.1 }
        if let (_, at) = coming {
            HStack(spacing: 8) {
                IconSquare(symbol: "alarm.fill", fill: Look.ochre, ink: Look.soot, side: 28)
                Text(dayAndTime(at, now: now))
                    .font(.headline.weight(.heavy)).foregroundStyle(Look.ochre).lineLimit(1)
                Spacer(minLength: 0)
            }.beastCard(Look.card, pad: 6).accessibilityIdentifier("nextCard")
        }
    }

    private var emptyCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                IconSquare(symbol: "list.number", fill: Look.orange, ink: Look.soot, side: 40)
                Text("Build your first list").font(Look.heavy(26)).foregroundStyle(Look.text)
            }
            Text("Up to seven tasks, minutes for each, done in one go.").font(.subheadline).foregroundStyle(Look.soft)
        }.beastCard().accessibilityIdentifier("emptyCard")
    }

    private var footer: some View {
        VStack(spacing: 6) {
            Text(full ? "7 of 7 lists. Archive or remove one to add another." : "\(lists.count) of \(Limits.maxLists) lists")
                .font(.footnote.weight(.semibold)).foregroundStyle(Look.soft).frame(maxWidth: .infinity)
                .accessibilityIdentifier("listCount")
            // 0.8: the archived lists wait behind a small button, shown only when there are any.
            if !store.archived.isEmpty {
                Button { showArchived = true } label: {
                    Label("Archived (\(store.archived.count))", systemImage: "archivebox.fill")
                        .font(.footnote.weight(.heavy)).foregroundStyle(Paint.of(3).ink)
                        .padding(.horizontal, 12).frame(minHeight: 30)
                        .background(Paint.of(3).fill, in: RoundedRectangle(cornerRadius: 8))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityIdentifier("archivedOpen")
            }
        }.padding(.top, 4)
    }

    /// A new list in the list page: empty, or filled from a draft (0.7). Nothing is saved until Save there.
    func newList(from draft: ListDraft? = nil, received: ListShare.Received? = nil) {
        guard !full else { store.say("7 of 7 lists. Archive or remove one to add another."); return }
        guard editing == nil else { return }
        // The first colour no other list has.
        let used = Set(lists.map(\.paint))
        let paint = (0..<Paint.all.count).first { !used.contains($0) } ?? 0
        var made = draft?.list(paint: received?.paint ?? paint) ?? BeastList(paint: paint, tasks: [BeastTask()])
        if let r = received { made.sound = r.sound; made.hard = r.hard }
        editing = made
        if let d = draft, d.leftOut > 0 { store.say("A list holds 7 tasks: \(d.leftOut) left out.") }
    }
}

extension ListsPage {
    /// A list file from a friend: opens as a NEW list, nothing saved until Save there.
    func openArrived() {
        guard let r = ListInbox.pending else { return }
        ListInbox.pending = nil
        guard editing == nil, !choosing, !showSettings, !showHistory, !showGuide, !showNews, !showArchived, sending == nil else {
            store.say("Close the open list first, then open the file again."); return
        }
        newList(from: r.draft, received: r)
    }
}

/// One list on the front page: a full-colour block with a toothed edge. Tap = open it; Start = run it.
struct ListCard: View {
    let list: BeastList
    let open: () -> Void
    let start: () -> Void
    var duplicate: () -> Void = {}
    var send: () -> Void = {}
    var archive: () -> Void = {}

    var body: some View {
        let paint = Paint.of(list.paint)
        HStack(spacing: 6) {
            Button(action: open) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(list.name.isEmpty ? "NO NAME" : list.name).font(Look.heavy(24)).textCase(.uppercase).foregroundStyle(paint.ink)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text(Schedule.summary(list, Schedule.calendar())).font(.caption.weight(.bold)).foregroundStyle(paint.ink).lineLimit(2)
                    if list.inCalendar || list.reminders || list.hard {
                        HStack(spacing: 8) {
                            if list.reminders, list.startMinute != nil { Label("Reminders", systemImage: "bell.fill") }
                            if list.inCalendar { Label("In Calendar", systemImage: "calendar") }
                            if list.hard { Label("Hard", systemImage: "lock.fill").accessibilityIdentifier("hard-\(list.name)") }   // 0.7
                        }.font(.caption2.weight(.bold)).foregroundStyle(paint.ink)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("list-\(list.name)")
            Button(action: start) {
                Image(systemName: "play.fill").resizable().scaledToFit().padding(.leading, 4)   // the play sign fills the button (0.4)
                    .frame(width: 58, height: 58).foregroundStyle(paint.ink).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel("Start \(list.name)").accessibilityIdentifier("start-\(list.name)")
        }
        .padding(.vertical, 7).padding(.trailing, 8).padding(.leading, 16)
        .frame(minHeight: 64)
        .background(alignment: .leading) { SpikeEdge().fill(Look.page).frame(width: 8).padding(.vertical, 6) }
        .background(paint.fill, in: RoundedRectangle(cornerRadius: 8))
        .contentShape(RoundedRectangle(cornerRadius: 8))
        // Hidden gesture: the list page still has Duplicate and Send.
        .contextMenu {
            Button { open() } label: { Label("Open", systemImage: "square.and.pencil") }
            Button { duplicate() } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
            Button { send() } label: { Label("Send to a friend", systemImage: "paperplane.fill") }
            Button { archive() } label: { Label("Archive", systemImage: "archivebox") }   // 0.8
        }
    }
}

/// For a page where something may be typed: a tapped reminder waits until he closes it.
private struct HoldsReminders: ViewModifier {
    @EnvironmentObject private var runs: RunCenter
    @State private var id = UUID()
    func body(content: Content) -> some View {
        content.onAppear { runs.typing(id, true) }.onDisappear { runs.typing(id, false) }
    }
}
extension View {
    func holdsReminders() -> some View { modifier(HoldsReminders()) }
}

/// Under the title of such a page, only while a tapped reminder waits.
struct ReminderWaitsLine: View {
    @EnvironmentObject private var runs: RunCenter
    var body: some View {
        if runs.reminderWaits {
            Label("The reminder you tapped waits until you close this page. A start waits 10 minutes at most.", systemImage: "bell.fill")
                .font(.subheadline.weight(.semibold)).foregroundStyle(Look.text).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading).beastCard(pad: 8).padding(.horizontal, 8).accessibilityIdentifier("reminderWaits")
        }
    }
}
