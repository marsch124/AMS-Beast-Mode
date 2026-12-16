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

    private var lists: [BeastList] { store.lists }
    private var full: Bool { lists.count >= Limits.maxLists }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                header
                if let r = runs.run { runningCard(r) }
                TimelineView(.periodic(from: .now, by: 30)) { t in nextCard(now: t.date) }
                if lists.isEmpty { emptyCard } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 6)], spacing: 6) {
                        ForEach(lists) { list in
                            ListCard(list: list, open: { editing = list }, start: { runs.start(list) })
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
            ListEditor(list: list, isNew: !store.lists.contains { $0.id == list.id })
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showHistory) { HistoryView() }
        .sheet(isPresented: $showGuide) { GuideView() }
        .sheet(isPresented: $showNews) { WhatsNewView() }
        .onReceive(NotificationCenter.default.publisher(for: .beastShowGuide)) { _ in showGuide = true }
        .onAppear {
            // Tests and pictures: "-open:list" (the first list), "-open:new", "-open:settings", "-open:log", "-open:guide", "-open:news".
            switch RunMode.openKey {
            case "list": editing = store.lists.first
            case "monthly": editing = store.lists.first { $0.isMonthly }
            case "new": newList()
            case "settings": showSettings = true
            case "log": showHistory = true
            case "guide": showGuide = true
            case "news": showNews = true
            default: break
            }
        }
        // Never while a list is open: that would throw away what is being typed.
        .onReceive(NotificationCenter.default.publisher(for: .beastNewList)) { _ in if editing == nil { newList() } }
        .onReceive(NotificationCenter.default.publisher(for: .beastShowSettings)) { _ in showSettings = true }
        .onReceive(NotificationCenter.default.publisher(for: .beastOpenList)) { note in
            if editing == nil, let id = note.object as? UUID, let list = store.lists.first(where: { $0.id == id }) { editing = list }
        }
    }

    /// The mark and the name, centred on the app's own colour.
    private var header: some View {
        HStack(spacing: 8) {
            BeastMarkView(color: Look.ivory).frame(width: 38, height: 38)
            Text("BEAST MODE").font(Look.heavy(34)).foregroundStyle(Look.ivory).lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
        .beastCard(Look.rust, pad: 8)
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }

    /// Settings sits down at the right, always in reach. (The log is in Settings.)
    private var settingsButton: some View {
        Button { showSettings = true } label: {
            Image(systemName: "gearshape.fill").font(.system(size: 24, weight: .bold))
                .frame(width: 46, height: 46).foregroundStyle(Look.ivory).background(Look.fur, in: RoundedRectangle(cornerRadius: 10))
        }.buttonStyle(.plain).accessibilityLabel("Settings").accessibilityIdentifier("openSettings")
            .frame(maxWidth: .infinity, alignment: .trailing).padding(.horizontal, 8).padding(.bottom, 6)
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
        if let (list, at) = coming {
            HStack(spacing: 8) {
                IconSquare(symbol: "alarm.fill", fill: Look.ochre, ink: Look.soot, side: 28)
                Text("\(list.name) · \(dayAndTime(at, now: now))")
                    .font(.footnote.weight(.heavy)).textCase(.uppercase).foregroundStyle(Look.ochre).lineLimit(2)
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
            Text(full ? "7 of 7 lists. Remove one to add another." : "\(lists.count) of \(Limits.maxLists) lists")
                .font(.footnote.weight(.semibold)).foregroundStyle(Look.soft).frame(maxWidth: .infinity)
                .accessibilityIdentifier("listCount")
            if !full {
                Button { newList() } label: { Label("NEW LIST", systemImage: "plus") }
                    .buttonStyle(SlabButton(Paint.of(4), size: 22, height: 44))
                    .frame(maxWidth: 420).frame(maxWidth: .infinity)
                    .accessibilityIdentifier("newList")
            }
        }.padding(.top, 4)
    }

    private func newList() {
        guard !full else { store.say("7 of 7 lists. Remove one to add another."); return }
        // The first colour no other list has.
        let used = Set(lists.map(\.paint))
        let paint = (0..<Paint.all.count).first { !used.contains($0) } ?? 0
        editing = BeastList(paint: paint, tasks: [BeastTask()])
    }
}

/// One list on the front page: a full-colour block with a toothed edge. Tap = open it; Start = run it.
struct ListCard: View {
    let list: BeastList
    let open: () -> Void
    let start: () -> Void

    var body: some View {
        let paint = Paint.of(list.paint)
        HStack(spacing: 6) {
            Button(action: open) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(list.name.isEmpty ? "NO NAME" : list.name).font(Look.heavy(24)).textCase(.uppercase).foregroundStyle(paint.ink)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text(Schedule.summary(list, Schedule.calendar())).font(.caption.weight(.bold)).foregroundStyle(paint.ink).lineLimit(2)
                    if list.inCalendar || list.reminders {
                        HStack(spacing: 8) {
                            if list.reminders, list.startMinute != nil { Label("Reminders", systemImage: "bell.fill") }
                            if list.inCalendar { Label("In Calendar", systemImage: "calendar") }
                        }.font(.caption2.weight(.bold)).foregroundStyle(paint.ink)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("list-\(list.name)")
            Button(action: start) {
                VStack(spacing: 0) {
                    Image(systemName: "play.fill").font(.system(size: 20, weight: .black))
                    Text("Start").font(.caption.weight(.heavy))
                }
                .foregroundStyle(paint.fill).frame(width: 52, height: 48).background(paint.ink, in: RoundedRectangle(cornerRadius: 8))
            }.buttonStyle(.plain).accessibilityIdentifier("start-\(list.name)")
        }
        .padding(.vertical, 7).padding(.trailing, 8).padding(.leading, 16)
        .frame(minHeight: 64)
        .background(alignment: .leading) { SpikeEdge().fill(Look.page).frame(width: 8).padding(.vertical, 6) }
        .background(paint.fill, in: RoundedRectangle(cornerRadius: 8))
        .contentShape(RoundedRectangle(cornerRadius: 8))
    }
}
