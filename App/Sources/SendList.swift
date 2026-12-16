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
        guard lists.count < Limits.maxLists else { say("7 of 7 lists. Archive or remove one to add another."); return nil }
        var copy = list
        copy.id = UUID(); copy.name += " 2"; copy.calendarEventID = nil; copy.inCalendar = false; copy.archivedAt = nil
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
    @State private var pictureURL: URL?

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
            ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // 0.7 (the owner's pick): the list as a picture card — what the friend sees, shown here first.
                VStack(alignment: .leading, spacing: 4) {
                    ShareCard(list: list).frame(maxWidth: 300).frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore).accessibilityLabel("The picture of \(list.name)").accessibilityIdentifier("sendCard")
                    if let pictureURL {
                        ShareLink(item: pictureURL) { Label("SEND AS PICTURE", systemImage: "photo.fill") }
                            .buttonStyle(SlabButton(paint, size: 22, height: 50)).accessibilityIdentifier("sendPicture")
                    } else {
                        Label("SEND AS PICTURE", systemImage: "photo.fill").font(Look.heavy(22)).foregroundStyle(paint.ink)
                            .frame(maxWidth: .infinity, minHeight: 50).background(paint.fill.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
                            .accessibilityIdentifier("sendPictureWaiting")
                    }
                    Text("The card above, for any chat. Anyone can see it.").font(.subheadline).foregroundStyle(Look.soft)
                }
                VStack(alignment: .leading, spacing: 4) {
                    ShareLink(item: ListShare.text(list)) {
                        Label("SEND AS TEXT", systemImage: "text.alignleft")
                    }.buttonStyle(SlabButton(Paint.of(1), size: 22, height: 50)).accessibilityIdentifier("sendText")
                    Text("Plain words, to copy or change.").font(.subheadline).foregroundStyle(Look.soft)
                }
                VStack(alignment: .leading, spacing: 4) {
                    if let fileURL {
                        ShareLink(item: fileURL) { Label("SEND FOR BEAST MODE", systemImage: "paperplane.fill") }
                            .buttonStyle(SlabButton(Paint.of(2), size: 22, height: 50)).accessibilityIdentifier("sendFile")
                    } else {
                        Label("SEND FOR BEAST MODE", systemImage: "paperplane.fill").font(Look.heavy(22)).foregroundStyle(Paint.of(2).ink)
                            .frame(maxWidth: .infinity, minHeight: 50).background(Paint.of(2).fill.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
                            .accessibilityIdentifier("sendFileWaiting")
                    }
                    Text("A friend who has Beast Mode taps the file and gets the list.").font(.subheadline).foregroundStyle(Look.soft)
                }
            }.padding(12)
            }
        }
        .background(Look.page.ignoresSafeArea())
        #if os(macOS)
        .frame(width: 420, height: 720)
        #endif
        .onAppear { writeFile(); writePicture() }
    }

    /// The card drawn as a PNG in the temporary folder (always in its day colours, three times as sharp).
    private func writePicture() {
        let renderer = ImageRenderer(content: ShareCard(list: list).frame(width: 360).environment(\.colorScheme, .light))
        renderer.scale = 3
        var png: Data?
        #if os(iOS)
        png = renderer.uiImage?.pngData()
        #else
        if let image = renderer.nsImage, let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) { png = rep.representation(using: .png, properties: [:]) }
        #endif
        let name = (ListShare.fileName(list) as NSString).deletingPathExtension + ".png"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        guard let png, (try? png.write(to: url, options: .atomic)) != nil else {
            store.say("The picture could not be made. Send it as text instead."); return
        }
        pictureURL = url
    }

    private func writeFile() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(ListShare.fileName(list))
        do { try ListShare.encode(list).write(to: url, options: .atomic); fileURL = url }
        catch { store.say("The file could not be made. Send it as text instead.") }
    }
}

/// 0.7: a list as a picture to send — the list's colour, the beast, every task with its minutes, the total.
/// Drawn in fixed sizes so the picture looks the same from every device.
struct ShareCard: View {
    let list: BeastList

    var body: some View {
        let paint = Paint.of(list.paint)
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    BeastMarkView(color: paint.ink).frame(width: 22, height: 22)
                    Text("BEAST MODE").font(Look.heavy(18)).foregroundStyle(paint.ink)
                    Spacer(minLength: 0)
                    if list.hard { Label("HARD MODE", systemImage: "lock.fill").font(.system(size: 11, weight: .heavy)).foregroundStyle(paint.ink) }
                }
                Text(list.name.isEmpty ? "NO NAME" : list.name).font(Look.heavy(40)).textCase(.uppercase).foregroundStyle(paint.ink)
                    .lineLimit(2).minimumScaleFactor(0.5).fixedSize(horizontal: false, vertical: true)
                Text("\(list.tasks.count) \(list.tasks.count == 1 ? "TASK" : "TASKS") \u{00B7} \(list.totalMinutes) MIN").font(Look.heavy(20)).foregroundStyle(paint.ink)
            }
            .padding(.horizontal, 14).padding(.top, 12).padding(.bottom, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(paint.fill)
            VStack(spacing: 4) {
                ForEach(Array(list.tasks.enumerated()), id: \.element.id) { i, task in
                    let p = Paint.of(i)
                    HStack(spacing: 8) {
                        Text("\(i + 1)").font(Look.heavy(18)).foregroundStyle(p.ink).frame(width: 26, height: 28).background(p.fill, in: RoundedRectangle(cornerRadius: 6))
                        Text(task.name).font(.system(size: 15, weight: .semibold)).foregroundStyle(Color(hex: 0x111113)).lineLimit(1).minimumScaleFactor(0.7)
                        Spacer(minLength: 4)
                        Text("\(task.minutes) min").font(.system(size: 13, weight: .heavy)).monospacedDigit().foregroundStyle(Color(hex: 0x111113))
                    }
                    .padding(.horizontal, 6).padding(.vertical, 3)
                    .background(Color(hex: 0xF0F0F3), in: RoundedRectangle(cornerRadius: 8))
                }
                Text("Up to seven tasks, done in one go.").font(.system(size: 11, weight: .semibold)).foregroundStyle(Color(hex: 0x4A4A50))
                    .frame(maxWidth: .infinity, alignment: .center).padding(.top, 4)
            }
            .padding(10)
            .background(Color.white)
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(paint.fill, lineWidth: 2))
        .environment(\.colorScheme, .light)
    }
}
