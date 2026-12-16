import SwiftUI
import BeastCore

/// A Beast Mode that is running: one task, the time in the biggest letters over a row of teeth, a very big Done,
/// four small buttons, and what comes next at the very bottom.
struct RunView: View {
    @EnvironmentObject private var runs: RunCenter
    @State private var askStop = false
    @State private var wasOver = false
    @State private var showNote = false
    @Environment(\.scenePhase) private var phase
    @ObservedObject private var nod = HeadNod.shared

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { t in
            if let run = runs.run { content(run, now: t.date) } else { Look.page.ignoresSafeArea() }
        }
        .background(Look.page.ignoresSafeArea())
        .confirmationDialog("End this Beast Mode now?", isPresented: $askStop, titleVisibility: .visible) {
            Button("End now", role: .destructive) { runs.stop() }
            Button("Keep going", role: .cancel) {}
        } message: { Text("The tasks that are left count as skipped. What you did is kept in the log.") }
    }

    private func content(_ run: ActiveRun, now: Date) -> some View {
        let paint = Paint.of(run.paint)
        let over = run.isOver(now)
        let left = run.remaining(now)
        return VStack(spacing: 8) {
            HStack {
                Text("\(run.listName) · TASK \(run.index + 1) OF \(run.steps.count)").font(Look.heavy(18)).textCase(.uppercase)
                    .foregroundStyle(Look.ochre).lineLimit(1).minimumScaleFactor(0.6).accessibilityIdentifier("runHeading")
                Spacer()
                Button { askStop = true } label: { Label("End", systemImage: "stop.fill").font(.subheadline.weight(.heavy)) }
                    .buttonStyle(.plain).foregroundStyle(Look.maroon).accessibilityIdentifier("runEnd")
            }
            // One block per task: done = moss, skipped = plum, the one that is on = orange, to come = grey.
            HStack(spacing: 4) {
                ForEach(Array(run.steps.enumerated()), id: \.offset) { i, s in
                    RoundedRectangle(cornerRadius: 2).frame(height: 8)
                        .foregroundStyle(i == run.index ? (over ? Look.over : Look.orange) : s.outcome == .done ? Look.moss : s.outcome == .skipped ? Look.skipped : Look.fur.opacity(0.45))
                }
            }
            Spacer(minLength: 0)
            clock(run, now: now, over: over, left: left)
            Text(run.current?.name ?? "").font(Look.heavy(38)).textCase(.uppercase).foregroundStyle(over ? Look.over : Look.orange)
                .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.5).accessibilityIdentifier("runTask")
            Spacer(minLength: 0)
            buttons(run, paint: paint, over: over)
            info(run, now: now)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(maxWidth: 520).frame(maxWidth: .infinity)
        // A buzz the moment the task's time is up (the sound comes from the alarm itself).
        .sensoryFeedback(.warning, trigger: over)
        .sensoryFeedback(.impact(weight: .heavy), trigger: run.index)
        .sheet(isPresented: $showNote) { ParagonNote(task: run.current?.name ?? "") }
        .onAppear { listen(run); if RunMode.openKey == "note" { showNote = true } }   // "-open:note": pictures only
        .onChange(of: run.isPaused) { _, _ in if let r = runs.run { listen(r) } }
        .onChange(of: showNote) { _, _ in if let r = runs.run { listen(r) } }
        .onChange(of: phase) { _, _ in if let r = runs.run { listen(r) } }
        .onDisappear { nod.stop() }
    }

    /// With AirPods on, a double nod is Done — only while the clock runs, the app is in front and no note is being typed.
    private func listen(_ run: ActiveRun) {
        if run.isPaused || showNote || phase != .active { nod.stop() } else { nod.start { runs.done() } }
    }

    /// The clock: the time in the biggest letters, and under it a row of teeth that go dark one by one.
    private func clock(_ run: ActiveRun, now: Date, over: Bool, left: Int) -> some View {
        let teeth = 24
        let lit = over ? teeth : Int((Double(teeth) * (1 - run.fraction(now))).rounded(.up))
        return VStack(spacing: 2) {
            Text(run.isPaused ? "PAUSED" : over ? "OVER TIME" : "LEFT").beastHeading(over ? Look.over : Look.soft)
            Text((over ? "+" : "") + ActiveRun.clock(left)).font(Look.heavy(132)).monospacedDigit()
                .foregroundStyle(over ? Look.over : Look.text).opacity(run.isPaused ? 0.5 : 1)
                .contentTransition(.numericText(countsDown: !over)).lineLimit(1).minimumScaleFactor(0.4)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("runClock")
            HStack(spacing: 3) {
                ForEach(0..<teeth, id: \.self) { i in
                    Tooth().fill(i < lit ? (over ? Look.over : Look.orange) : Look.fur.opacity(0.3)).frame(height: 26)
                }
            }
            .animation(.linear(duration: 0.4), value: lit)
            .accessibilityElement().accessibilityLabel("Time left").accessibilityValue("\(lit) of \(teeth)").accessibilityIdentifier("runTeeth")
            Text("of \((run.current?.plannedSeconds ?? 0) / 60) min").font(.footnote.weight(.bold)).foregroundStyle(Look.soft)
        }
    }

    /// What comes next and when it all ends — quiet, at the very bottom.
    private func info(_ run: ActiveRun, now: Date) -> some View {
        let late = run.lateMinutes(now)
        return VStack(alignment: .leading, spacing: 2) {
            if let next = run.next {
                Label("Next: \(next.name) · \(next.plannedSeconds / 60) min", systemImage: "arrow.turn.down.right")
            } else {
                Label("Last task", systemImage: "flag.checkered")
            }
            Label("Ends \(clockTime(run.projectedEnd(now)))" + (late > 0 ? " · \(late) min late" : late < 0 ? " · \(-late) min early" : " · on time"),
                  systemImage: "clock")
            switch nod.state {
            case .listening: Label("AirPods on: nod twice = Done", systemImage: "airpods")
            case .notAllowed: Label("Nod twice = Done needs Motion allowed for Beast Mode", systemImage: "airpods")
            default: EmptyView()
            }
        }
        .font(.subheadline).foregroundStyle(Look.soft).lineLimit(1).minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .beastCard(pad: 8).accessibilityIdentifier("runInfo")
    }

    private func small(_ symbol: String, _ word: String, _ key: String) -> some View {
        VStack(spacing: 2) {
            Image(systemName: symbol).font(.system(size: 20, weight: .black))
            HStack(spacing: 3) { Text(word).lineLimit(1).minimumScaleFactor(0.6); KeyHint(key: key) }
        }
    }

    private func buttons(_ run: ActiveRun, paint: Paint, over: Bool) -> some View {
        VStack(spacing: 6) {
            Button { runs.done() } label: { HStack(spacing: 10) { Image(systemName: "checkmark"); Text("DONE"); KeyHint(key: "↩") } }
                .buttonStyle(SlabButton(Paint.of(1), size: 56, height: 104))
                .keyboardShortcut(.defaultAction).accessibilityIdentifier("runDone")
            HStack(spacing: 6) {
                Button { runs.pauseOrResume() } label: { small(run.isPaused ? "play.fill" : "pause.fill", run.isPaused ? "RESUME" : "PAUSE", "P") }
                    .buttonStyle(SlabButton(Paint.of(3), size: 14, height: 54)).keyboardShortcut("p", modifiers: []).accessibilityIdentifier("runPause")
                Button { runs.addMinute() } label: { small("plus", "1 MIN", "1") }
                    .buttonStyle(SlabButton(Paint.of(5), size: 14, height: 54)).keyboardShortcut("1", modifiers: []).accessibilityIdentifier("runAddMinute")
                Button { runs.skip() } label: { small("forward.end.fill", "SKIP", "S") }
                    .buttonStyle(SlabButton(Paint.of(2), size: 14, height: 54)).keyboardShortcut("s", modifiers: []).accessibilityIdentifier("runSkip")
                Button { showNote = true } label: { small("tray.and.arrow.down.fill", "PARAGON", "N") }
                    .buttonStyle(SlabButton(Paint.of(6), size: 14, height: 54)).keyboardShortcut("n", modifiers: []).accessibilityIdentifier("runParagon")
            }
        }
    }
}

/// One tooth of the clock's row: a block with a pointed lower end.
struct Tooth: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - r.height * 0.4)); p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY - r.height * 0.4)); p.closeSubpath()
        return p
    }
}

/// A thought that comes up in the middle of a task: write it down and send it to PARAGON's Inbox,
/// through PARAGON's own quick-capture link. The clock runs on.
struct ParagonNote: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let task: String
    @State private var text = ""
    @FocusState private var typing: Bool

    static func link(_ text: String) -> URL? {
        var parts = URLComponents()
        parts.scheme = "amspara"; parts.host = "capture"
        parts.queryItems = [URLQueryItem(name: "text", value: text), URLQueryItem(name: "target", value: "inbox")]
        return parts.url
    }

    private var clean: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func send() {
        guard !clean.isEmpty, let url = Self.link(clean) else { return }
        let store = store
        openURL(url) { ok in
            Task { @MainActor in store.say(ok ? "Sent to PARAGON's Inbox." : "PARAGON did not open. Is it on this device?") }
        }
        dismiss()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("noteCancel")
                Spacer()
                Text("To PARAGON").font(.headline).foregroundStyle(Look.text)
                Spacer()
                Button("Send") { send() }.fontWeight(.heavy).keyboardShortcut(.return, modifiers: .command).disabled(clean.isEmpty)
                    .accessibilityIdentifier("noteSend")
            }
            .buttonStyle(.plain).foregroundStyle(Paint.of(6).fill).font(.body.weight(.semibold))
            HStack(spacing: 8) {
                IconSquare(symbol: "tray.and.arrow.down.fill", fill: Paint.of(6).fill, ink: Paint.of(6).ink)
                Text("Goes to PARAGON's Inbox. The clock runs on.").font(.subheadline).foregroundStyle(Look.soft)
            }
            TextEditor(text: $text).font(.body).foregroundStyle(Look.text).scrollContentBackground(.hidden)
                .padding(6).frame(minHeight: 110).background(Look.field, in: RoundedRectangle(cornerRadius: 8))
                .focused($typing).accessibilityIdentifier("noteText")
            #if os(macOS)
            Text("Return = new line · Command Return = Send · Esc = Cancel").font(.caption).foregroundStyle(Look.soft)
            #endif
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Look.page.ignoresSafeArea())
        #if os(macOS)
        .frame(width: 420, height: 260)
        #else
        .presentationDetents([.medium])
        #endif
        .onAppear { typing = true }
    }
}
