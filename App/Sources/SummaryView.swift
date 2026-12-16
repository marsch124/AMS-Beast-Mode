import SwiftUI
import BeastCore

/// What one finished Beast Mode came to: three figures, then every task with planned and real minutes.
struct RunFacts: View {
    let record: RunRecord

    private func minutes(_ seconds: Int) -> String {
        seconds % 60 == 0 || seconds >= 600 ? "\(Int((Double(seconds) / 60).rounded())) min" : String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    var body: some View {
        let diff = Int((Double(record.actualSeconds - record.plannedSeconds) / 60).rounded())
        VStack(alignment: .leading, spacing: 6) {
            if record.hard {   // 0.7: run with no Pause and no Skip
                Label("Hard mode", systemImage: "lock.fill").font(.caption.weight(.heavy)).textCase(.uppercase).foregroundStyle(Look.maroon)
                    .accessibilityIdentifier("factsHard")
            }
            HStack(spacing: 6) {
                tile("checkmark", "Done", "\(record.doneCount) of \(record.results.count)", Paint.of(2))
                tile("clock.fill", "Time", "\(minutes(record.actualSeconds))", Paint.of(1))
                tile(diff > 0 ? "tortoise.fill" : "hare.fill", diff > 0 ? "Late" : diff < 0 ? "Early" : "On time", diff == 0 ? "0 min" : "\(abs(diff)) min", Paint.of(diff > 0 ? 4 : 5))
            }
            VStack(spacing: 3) {
                ForEach(Array(record.results.enumerated()), id: \.offset) { _, r in
                    HStack(spacing: 8) {
                        IconSquare(symbol: r.outcome == .done ? "checkmark" : "forward.end.fill", fill: r.outcome == .done ? Look.moss : Look.skipped,
                                   ink: r.outcome == .done ? Paint.of(2).ink : Look.skippedInk, side: 28)
                        Text(r.name).font(.body.weight(.semibold)).foregroundStyle(Look.text).lineLimit(1)
                        Spacer(minLength: 4)
                        Text(r.outcome == .skipped ? "Skipped" : "\(minutes(r.actualSeconds)) of \(minutes(r.plannedSeconds))")
                            .font(.subheadline.weight(.bold)).monospacedDigit()
                            .foregroundStyle(r.outcome == .skipped ? Look.skipped : r.actualSeconds > r.plannedSeconds ? Look.over : Look.moss)
                    }
                }
            }.beastCard()
        }
    }

    private func tile(_ symbol: String, _ title: String, _ value: String, _ paint: Paint) -> some View {
        VStack(spacing: 0) {
            Image(systemName: symbol).font(.system(size: 22, weight: .black))
            Text(value).font(Look.heavy(26)).lineLimit(1).minimumScaleFactor(0.6)
            Text(title).font(.caption.weight(.heavy)).textCase(.uppercase)
        }
        .foregroundStyle(paint.ink).frame(maxWidth: .infinity).padding(.vertical, 8)
        .background(paint.fill, in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .combine)
    }
}

/// Shown right after the last task: the list's name very big, the facts, Done.
struct SummaryView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var runs: RunCenter
    let record: RunRecord
    @State private var shownAt = Date()

    /// Done closes the summary. On the Mac, Return also ticked the last task: a Return still held down (a key
    /// repeat) or pressed within a second of the summary showing is ignored, so it is not closed unseen.
    private func close() {
        #if os(macOS)
        if NSApp.currentEvent?.type == .keyDown, NSApp.currentEvent?.isARepeat == true || Date().timeIntervalSince(shownAt) < 1 { return }
        #endif
        runs.finished = nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 6) {
                        BeastMarkView(color: Paint.of(record.paint).fill).frame(width: 26, height: 26)
                        Text("BEAST MODE DONE").font(Look.heavy(20)).foregroundStyle(Look.soft).lineLimit(1)
                    }
                    Text(record.listName).font(Look.heavy(64)).textCase(.uppercase).foregroundStyle(Paint.of(record.paint).fill)
                        .lineLimit(2).minimumScaleFactor(0.5).accessibilityIdentifier("summaryListName")
                }.accessibilityIdentifier("summaryTitle")
                RunFacts(record: record)
                // 0.9: a one-off list run to its end went to Archived by itself — one line, with Undo.
                if runs.movedToArchive == record.listID {
                    HStack(spacing: 8) {
                        IconSquare(symbol: "archivebox.fill", fill: Paint.of(3).fill, ink: Paint.of(3).ink, side: 28)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Moved to Archived").font(.subheadline.weight(.bold)).foregroundStyle(Look.text)
                            Text("It was set for one day, and it is done.").font(.caption).foregroundStyle(Look.soft)
                        }.accessibilityElement(children: .combine).accessibilityIdentifier("movedToArchived")
                        Spacer(minLength: 4)
                        Button { runs.undoMoveToArchive() } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
                            .buttonStyle(SlabButton(Paint.of(2), size: 15, height: 30)).fixedSize()
                            .accessibilityIdentifier("movedToArchivedUndo")
                    }.beastCard(pad: 8)
                }
                // 0.7: the proof photo — the run as the store holds it now (it changes when a photo is kept).
                ProofPhotoSection(record: store.runs.first { $0.id == record.id } ?? record)
                Button { close() } label: { HStack(spacing: 8) { Image(systemName: "checkmark"); Text("DONE"); KeyHint(key: "↩") } }
                    .buttonStyle(SlabButton(Paint.of(1), size: 24, height: 46)).keyboardShortcut(.defaultAction).accessibilityIdentifier("summaryDone")
            }
            .padding(12).frame(maxWidth: 520).frame(maxWidth: .infinity)
        }
        .background(Look.page.ignoresSafeArea())
        .sensoryFeedback(.success, trigger: record.id)
        .onAppear { shownAt = Date() }
    }
}

/// The log: every Beast Mode that was run, newest first.
struct HistoryView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var open: UUID?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Log").font(Look.heavy(28)).foregroundStyle(Look.text)
                Spacer()
                Button("Done") { dismiss() }.buttonStyle(.plain).font(.body.weight(.heavy)).foregroundStyle(Look.rust)
                    .keyboardShortcut(.cancelAction).accessibilityIdentifier("logDone")
            }.padding(.horizontal, 12).padding(.vertical, 10)
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    if store.runs.isEmpty {
                        HStack(spacing: 8) {
                            IconSquare(symbol: "flame.fill", fill: Look.orange, ink: Look.soot, side: 40)
                            Text("Your finished Beast Modes land here.").font(.subheadline.weight(.semibold)).foregroundStyle(Look.soft)
                        }.beastCard()
                    }
                    ForEach(store.runs) { run in row(run) }
                }.padding(8)
            }
        }
        .background(Look.page.ignoresSafeArea())
        #if os(macOS)
        .frame(width: 480, height: 640)
        #endif
        // Pictures: "-open:log -show:proof" opens the first row with an invented proof photo.
        .onAppear { if ProofPicture.invented { open = store.runs.first?.id } }
    }

    /// Pictures only: the first row stands in with an invented proof photo.
    private func invented(_ run: RunRecord) -> Bool { ProofPicture.invented && run.id == store.runs.first?.id }

    private func row(_ run: RunRecord) -> some View {
        let paint = Paint.of(run.paint)
        let f = DateFormatter(); f.locale = Locale(identifier: "en_GB"); f.dateFormat = "EEE d MMM · HH:mm"
        return VStack(alignment: .leading, spacing: 6) {
            Button { withAnimation(.snappy(duration: 0.2)) { open = open == run.id ? nil : run.id } } label: {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(run.listName).font(Look.heavy(20)).textCase(.uppercase).foregroundStyle(paint.ink).lineLimit(1)
                        Text("\(f.string(from: run.startedAt)) · \(run.doneCount) of \(run.results.count) done · \(Int((Double(run.actualSeconds) / 60).rounded())) min")
                            .font(.caption.weight(.bold)).foregroundStyle(paint.ink)
                        if run.hard {   // 0.7
                            Label("Hard mode", systemImage: "lock.fill").font(.caption2.weight(.heavy)).foregroundStyle(paint.ink)
                                .accessibilityIdentifier("logHard-\(run.listName)")
                        }
                    }
                    Spacer()
                    if run.photo != nil || invented(run) {
                        Label("Photo", systemImage: "camera.fill").font(.caption.weight(.heavy)).foregroundStyle(paint.ink)
                            .accessibilityIdentifier("logPhoto-\(run.listName)")
                    }
                    Label(open == run.id ? "Less" : "More", systemImage: open == run.id ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.heavy)).foregroundStyle(paint.ink)
                }
                .padding(8).background(paint.fill, in: RoundedRectangle(cornerRadius: 8)).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("log-\(run.listName)")
            if open == run.id {
                RunFacts(record: run)
                if run.photo != nil || invented(run) { ProofPhotoBlock(record: run, invented: invented(run)) }
                Button { if store.remove(run) { store.removePhotoFile(of: run) } } label: { Label("Remove from log", systemImage: "trash.fill") }
                    .buttonStyle(SlabButton(Paint.of(4), size: 15, height: 32))
            }
        }
    }
}
