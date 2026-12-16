import SwiftUI
import BeastCore

/// 0.8: the archived lists. An archived list is off the front page, has no reminders, no calendar event and no
/// Siri start, and is not one of the seven. Each can be brought back (when fewer than seven lists are on the
/// front page) or removed. Every change here happens at once, so the page has Done only (Escape on the Mac).
/// 0.10: a one-off list (one day, a start time) also has Run again: its page opens with a new day, and Save there
/// brings it back.
struct ArchivedPage: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var removing: BeastList?
    @State private var lastAgain: UUID?
    @State private var problem: String?
    /// 0.10: Run again — the archived one-off as a draft with its next possible day, open in the list page.
    @State private var again: BeastList?

    private var full: Bool { store.data.isFull }
    private static let fullLine = "7 of 7 lists on the front page. Archive or remove one there before you bring a list back."

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Archived").font(Look.heavy(28)).foregroundStyle(Look.text)
                Spacer()
                Button("Done") { dismiss() }.buttonStyle(.plain).font(.body.weight(.heavy)).foregroundStyle(Look.rust)
                    .keyboardShortcut(.cancelAction).accessibilityIdentifier("archivedDone")
            }.padding(.horizontal, 12).padding(.vertical, 10)
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Archived lists rest here: no reminders, no calendar event, not one of your seven. Their Beast Modes stay in the log.")
                        .font(.subheadline).foregroundStyle(Look.soft).fixedSize(horizontal: false, vertical: true)
                    if full || problem != nil {
                        Label(problem ?? Self.fullLine, systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline.weight(.bold)).foregroundStyle(Look.text)
                            .fixedSize(horizontal: false, vertical: true).beastCard(pad: 8)
                            .accessibilityIdentifier("archivedFull")
                    }
                    if store.archived.isEmpty {
                        HStack(spacing: 8) {
                            IconSquare(symbol: "archivebox.fill", fill: Paint.of(3).fill, ink: Paint.of(3).ink, side: 40)
                            Text("No archived lists.").font(.subheadline.weight(.semibold)).foregroundStyle(Look.soft)
                        }.beastCard().accessibilityIdentifier("archivedEmpty")
                    }
                    ForEach(store.archived) { list in row(list) }
                }.padding(8)
            }
        }
        .background(Look.page.ignoresSafeArea())
        #if os(macOS)
        .frame(width: 480, height: 560)
        #endif
        .confirmationDialog("Remove \(removing?.name ?? "")?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                            titleVisibility: .visible) {
            Button("Remove list", role: .destructive) { if let l = removing { remove(l) } }
            Button("Cancel", role: .cancel) {}
        } message: { Text("The list goes for good. Beast Modes you already ran stay in the log.") }
        // The last one left the archive: nothing more to do here.
        // (While Run again's page is open, its closing decides — two pages must not close at the same moment.)
        .onChange(of: store.archived.count) { _, n in if n == 0, again == nil { dismiss() } }
        .sheet(item: $again, onDismiss: ranAgain) { list in ListEditor(list: list, isNew: false, runAgain: true) }
        .onChange(of: full) { _, _ in problem = nil }
    }

    private func row(_ list: BeastList) -> some View {
        let paint = Paint.of(list.paint)
        let f = DateFormatter(); f.locale = Locale(identifier: "en_GB"); f.dateFormat = "d MMM yyyy"
        let n = list.tasks.count
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                IconSquare(symbol: "archivebox.fill", fill: paint.fill, ink: paint.ink)
                VStack(alignment: .leading, spacing: 0) {
                    Text(list.name.isEmpty ? "NO NAME" : list.name).font(Look.heavy(22)).textCase(.uppercase).foregroundStyle(Look.text)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text("\(n) task" + (n == 1 ? "" : "s") + " · \(list.totalMinutes) min · archived \(f.string(from: list.archivedAt ?? Date()))")
                        .font(.caption.weight(.bold)).foregroundStyle(Look.soft).lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine).accessibilityIdentifier("archived-\(list.name)")
            if ArchiveRule.canRunAgain(list) {
                Button { runAgain(list) } label: { Label("Run again on a new day", systemImage: "arrow.clockwise") }
                    .buttonStyle(SlabButton(Paint.of(5), size: 17, height: 36)).accessibilityIdentifier("runAgain")
            }
            HStack(spacing: 6) {
                Button { bringBack(list) } label: { Label("Bring back", systemImage: "arrow.uturn.backward") }
                    .buttonStyle(SlabButton(Paint.of(2), size: 17, height: 36)).accessibilityIdentifier("bringBack-\(list.name)")
                Button { removing = list } label: { Label("Remove", systemImage: "trash.fill") }
                    .buttonStyle(SlabButton(Paint.of(4), size: 17, height: 36)).accessibilityIdentifier("removeArchived-\(list.name)")
            }
        }.beastCard()
    }

    private func bringBack(_ list: BeastList) {
        guard !store.needsUpdate else { problem = "Update this device first."; return }
        guard !full else { problem = Self.fullLine; return }
        problem = nil
        store.bringBack(list)
    }

    /// Run again: the list's page as a draft, its day set to the next possible one at its time (today while that
    /// time is still ahead). Nothing is changed until Save there.
    private func runAgain(_ list: BeastList) {
        guard !store.needsUpdate else { problem = "Update this device first."; return }
        guard !full else { problem = Self.fullLine; return }
        problem = nil
        var draft = list
        draft.archivedAt = nil
        draft.day = ArchiveRule.nextDay(minute: list.startMinute ?? 0, now: Date(), Schedule.calendar())
        lastAgain = list.id
        again = draft
    }

    /// Run again's page closed. Saved: the list is on the front page now, so this page closes too and shows it.
    private func ranAgain() {
        if let id = lastAgain, store.lists.contains(where: { $0.id == id }) { dismiss() }
        else if store.archived.isEmpty { dismiss() }
        lastAgain = nil
    }

    private func remove(_ list: BeastList) {
        guard !store.needsUpdate else { problem = "Update this device first."; return }
        let store = store
        store.remove(list)
        if list.calendarEventID != nil { Task { @MainActor in if let p = await CalendarSync.remove(list) { store.say(p) } } }
    }
}
