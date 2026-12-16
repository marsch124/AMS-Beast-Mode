import SwiftUI
import BeastCore

extension Notification.Name {
    /// A list file from a friend arrived (carries a `ListShare.Received`).
    static let beastDraftArrived = Notification.Name("beastDraftArrived")
}

/// A received list waits here until the front page can open it (a cold start may be faster than the page).
enum ListInbox {
    static var pending: ListShare.Received?

    /// Reads a ".beastlist" file: at most 20 KB. nil = not a Beast Mode list.
    static func read(_ url: URL) -> ListShare.Received? {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let h = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? h.close() }
        guard let data = try? h.read(upToCount: ListShare.maxBytes + 1) else { return nil }
        return ListShare.decode(data)
    }
}

extension Store {
    /// The one place a list is duplicated: "<name> 2", new ids, calendar off, the first colour no other list has.
    /// nil (with a line on screen) at 7 lists.
    @discardableResult
    func duplicate(_ list: BeastList) -> BeastList? {
        guard lists.count < Limits.maxLists else { say("7 of 7 lists. Remove one to add another."); return nil }
        var copy = list
        copy.id = UUID(); copy.name += " 2"; copy.calendarEventID = nil; copy.inCalendar = false
        copy.tasks = copy.tasks.map { BeastTask(name: $0.name, minutes: $0.minutes) }
        let used = Set(lists.map(\.paint))
        copy.paint = (0..<Paint.all.count).first { !used.contains($0) } ?? list.paint
        guard save(copy) else { return nil }
        say("Duplicated as \(copy.name).")
        return copy
    }
}

/// Send a list to a friend: as text anyone can read, or as a file Beast Mode opens.
struct SendListView: View {
    let list: BeastList
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var fileURL: URL?

    var body: some View {
        let paint = Paint.of(list.paint)
        VStack(spacing: 0) {
            HStack {
                Text("Done").hidden()
                Spacer()
                Text("SEND LIST").font(.headline.weight(.heavy)).foregroundStyle(Look.blue)
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("sendDone")
            }
            .buttonStyle(.plain).foregroundStyle(Look.rust).font(.body.weight(.semibold))
            .padding(.horizontal, 12).padding(.vertical, 10)
            VStack(alignment: .leading, spacing: 14) {
                Text(list.name).font(Look.heavy(24)).textCase(.uppercase).foregroundStyle(paint.fill).lineLimit(1).minimumScaleFactor(0.6)
                VStack(alignment: .leading, spacing: 4) {
                    ShareLink(item: ListShare.text(list)) {
                        Label("SEND AS TEXT", systemImage: "text.alignleft")
                    }.buttonStyle(SlabButton(Paint.of(1), size: 22, height: 50)).accessibilityIdentifier("sendText")
                    Text("Anyone can read it.").font(.subheadline).foregroundStyle(Look.soft)
                }
                VStack(alignment: .leading, spacing: 4) {
                    if let fileURL {
                        ShareLink(item: fileURL) { Label("SEND FOR BEAST MODE", systemImage: "flame.fill") }
                            .buttonStyle(SlabButton(Paint.of(2), size: 22, height: 50)).accessibilityIdentifier("sendFile")
                    } else {
                        Label("SEND FOR BEAST MODE", systemImage: "flame.fill").font(Look.heavy(22)).foregroundStyle(Paint.of(2).ink)
                            .frame(maxWidth: .infinity, minHeight: 50).background(Paint.of(2).fill.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
                            .accessibilityIdentifier("sendFileWaiting")
                    }
                    Text("A friend who has Beast Mode taps the file and gets the list.").font(.subheadline).foregroundStyle(Look.soft)
                }
                Spacer(minLength: 0)
            }.padding(12)
        }
        .background(Look.page.ignoresSafeArea())
        #if os(macOS)
        .frame(width: 420, height: 380)
        #endif
        .onAppear { writeFile() }
    }

    private func writeFile() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(ListShare.fileName(list))
        do { try ListShare.encode(list).write(to: url, options: .atomic); fileURL = url }
        catch { store.say("The file could not be made. Send it as text instead.") }
    }
}
