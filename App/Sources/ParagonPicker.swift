import SwiftUI
import BeastCore

/// 0.7: pick from today's PARAGON actions. Reads PARAGON's small snapshot file, never writes to it.
struct ParagonPicker: View {
    let onDraft: (ListDraft?) -> Void
    enum Loaded: Equatable { case waiting, none, unreadable, actions([ParagonToday.Action]) }
    @State private var loaded: Loaded = .waiting
    @State private var ticked: Set<Int> = []
    private let paint = Paint.of(5)   // Storm blue: plum means "skipped" elsewhere (one sign, one meaning)

    var body: some View {
        Group {
            switch loaded {
            // Not EmptyView: an .onAppear on an empty Group never runs (known SwiftUI trap), and the page stayed blank.
            case .waiting: ProgressView().frame(maxWidth: .infinity, minHeight: 60)
            case .none: message("PARAGON has left nothing here yet. Open PARAGON once, then come back.")
            case .unreadable: message("PARAGON's list could not be read.")
            case .actions(let a) where a.isEmpty: message("PARAGON has no actions for today.")
            case .actions(let a): list(a)
            }
        }
        .onAppear { if loaded == .waiting { load() } }
    }

    private func message(_ s: String) -> some View {
        Text(s).font(.subheadline.weight(.semibold)).foregroundStyle(Look.text).beastCard().accessibilityIdentifier("paragonMessage")
    }

    private func list(_ actions: [ParagonToday.Action]) -> some View {
        let full = ticked.count >= Limits.maxTasks
        return VStack(spacing: 6) {
            ForEach(Array(actions.enumerated()), id: \.offset) { i, a in
                let on = ticked.contains(i)
                let blocked = full && !on
                Button { if on { ticked.remove(i) } else if !full { ticked.insert(i) } } label: {
                    HStack(spacing: 8) {
                        Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 24, weight: .bold))
                            .foregroundStyle(paint.fill).frame(width: 30)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(a.title).font(.body.weight(.semibold)).foregroundStyle(Look.text).lineLimit(2)
                            let sub = [a.note, a.due].filter { !$0.isEmpty }.joined(separator: " · ")
                            if !sub.isEmpty { Text(sub).font(.caption).foregroundStyle(Look.soft).lineLimit(1) }
                        }
                        Spacer(minLength: 0)
                    }
                    .opacity(blocked ? 0.4 : 1)
                    .beastCard()
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain).disabled(blocked).accessibilityIdentifier("paragon-row-\(i)")
                .accessibilityValue(on ? "ticked" : "not ticked")
            }
            if full {
                Text("A list holds 7 tasks.").font(.footnote.weight(.semibold)).foregroundStyle(Look.soft).accessibilityIdentifier("paragonFull")
            }
            Button {
                let picked = ticked.sorted().map { actions[$0].title }
                onDraft(ListDraft(name: "PARAGON today", items: picked.map { ListDraft.Item($0, 5) }))
            } label: {
                Text(ticked.isEmpty ? "TICK AT LEAST ONE" : "USE \(ticked.count) TASK\(ticked.count == 1 ? "" : "S")")
            }
            .buttonStyle(SlabButton(paint, size: 22, height: 46)).disabled(ticked.isEmpty)
            .opacity(ticked.isEmpty ? 0.55 : 1).accessibilityIdentifier("paragonUse")
        }
    }

    private func load() {
        let result: Loaded
        if RunMode.isUITest {
            result = .actions(["Call the plumber", "Book the dentist", "Send the invoice", "Water the plants", "Plan the trip"]
                .enumerated().map { ParagonToday.Action(title: $1, note: ["Home", "Health", "Work", "Home", "Leisure"][$0], due: $0 < 2 ? "today" : "") })
        } else {
            result = Self.read()
        }
        loaded = result
        if case .actions(let a) = result { ticked = Set(0..<min(a.count, Limits.maxTasks)) }
    }

    /// Read-only, at most 200 KB.
    private static func read() -> Loaded {
        guard let folder = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: ParagonNote.group) else { return .none }
        let url = folder.appendingPathComponent(ParagonToday.fileName)
        guard FileManager.default.fileExists(atPath: url.path) else { return .none }
        guard let h = try? FileHandle(forReadingFrom: url) else { return .unreadable }
        defer { try? h.close() }
        guard let data = try? h.read(upToCount: ParagonToday.maxBytes + 1), data.count <= ParagonToday.maxBytes,
              let items = ParagonToday.parse(data) else { return .unreadable }
        return .actions(items)
    }
}
