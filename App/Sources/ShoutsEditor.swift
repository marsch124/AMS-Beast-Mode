import SwiftUI
import BeastCore

/// 0.7 (the owner's wish): his own shouts — add one, change one, remove one, or take the first seven back.
/// Cancel and Save on top. The shouts are kept with the lists, so the iPhone and the Mac say the same.
struct ShoutsEditor: View {
    struct Line: Identifiable, Equatable { let id = UUID(); var text: String }

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var lines: [Line] = []
    @FocusState private var focus: UUID?

    private var kept: [String] { QuoteBag.clean(lines.map(\.text)) }
    private var full: Bool { lines.count >= QuoteBag.maxShouts }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Cancel") { Shout.shared.stop(); dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("shoutsCancel")
                Spacer()
                Text("YOUR SHOUTS").font(.headline.weight(.heavy)).foregroundStyle(Look.blue)
                Spacer()
                Button("Save") { save() }.fontWeight(.heavy).keyboardShortcut("s").accessibilityIdentifier("shoutsSave")
            }
            .buttonStyle(.plain).foregroundStyle(Look.rust).font(.body.weight(.semibold))
            .padding(.horizontal, 12).padding(.vertical, 10)
            ReminderWaitsLine()
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    Text("One of these is said after the task\u{2019}s name when a task starts. Each comes once before any comes again.")
                        .font(.subheadline).foregroundStyle(Look.soft)
                    VStack(spacing: 4) {
                        ForEach($lines) { $line in row($line) }
                        if lines.isEmpty {
                            Text("No shouts: only the task\u{2019}s name is said.").font(.subheadline.weight(.semibold)).foregroundStyle(Look.soft)
                                .frame(maxWidth: .infinity, alignment: .leading).accessibilityIdentifier("shoutsNone")
                        }
                    }.beastCard()
                    if full {
                        Text("\(QuoteBag.maxShouts) of \(QuoteBag.maxShouts) shouts. Remove one to add another.").font(.footnote.weight(.semibold)).foregroundStyle(Look.soft)
                    } else {
                        Button { let l = Line(text: ""); lines.append(l); focus = l.id } label: {
                            Label("ADD SHOUT", systemImage: "plus.circle.fill").frame(maxWidth: .infinity)
                        }.buttonStyle(SlabButton(Paint.of(2), size: 22, height: 52)).accessibilityIdentifier("shoutsAdd")
                    }
                    Button { lines = QuoteBag.quotes.map { Line(text: $0) } } label: {
                        Label("Take the first seven back", systemImage: "arrow.uturn.backward").frame(maxWidth: .infinity)
                    }.buttonStyle(SlabButton(Paint.of(5), size: 17, height: 36)).accessibilityIdentifier("shoutsReset")
                }.padding(8)
            }
        }
        .background(Look.page.ignoresSafeArea())
        .holdsReminders()
        #if os(macOS)
        .frame(width: 480, height: 640)
        #endif
        .onAppear { lines = (store.data.settings.shouts ?? QuoteBag.quotes).map { Line(text: $0) } }
    }

    private func row(_ line: Binding<Line>) -> some View {
        let text = line.wrappedValue.text.trimmingCharacters(in: .whitespacesAndNewlines)
        return HStack(spacing: 6) {
            TextField("e.g. Stay hard!", text: line.text, axis: .vertical).lineLimit(1...3)
                .textFieldStyle(.seen).font(.body.weight(.semibold)).foregroundStyle(Look.text)
                .focused($focus, equals: line.wrappedValue.id)
                .accessibilityIdentifier("shoutText")
            Button { Shout.shared.say(text) } label: {
                Label("Hear", systemImage: "speaker.wave.2.fill").labelStyle(.titleAndIcon).font(.caption.weight(.heavy))
                    .foregroundStyle(Look.soot).padding(.horizontal, 8).frame(minHeight: 30).background(Look.ochre, in: RoundedRectangle(cornerRadius: 7))
            }.buttonStyle(.plain).disabled(text.isEmpty).opacity(text.isEmpty ? 0.4 : 1).accessibilityIdentifier("shoutHear")
            Button { let id = line.wrappedValue.id; if focus == id { focus = nil }; lines.removeAll { $0.id == id } } label: {
                Label("Remove", systemImage: "trash.fill").labelStyle(.titleAndIcon).font(.caption.weight(.heavy))
                    .foregroundStyle(Paint.of(4).ink).padding(.horizontal, 8).frame(minHeight: 30).background(Paint.of(4).fill, in: RoundedRectangle(cornerRadius: 7))
            }.buttonStyle(.plain).accessibilityIdentifier("shoutRemove")
        }
        .padding(.horizontal, 6).padding(.vertical, 3)
        .background(Look.field, in: RoundedRectangle(cornerRadius: 8))
    }

    private func save() {
        Shout.shared.stop()
        let list = kept
        // The same seven the app came with: keep "nothing chosen", so a later change of the built-in ones still shows.
        store.updateSettings { $0.shouts = list == QuoteBag.quotes ? nil : list }
        dismiss()
    }
}
