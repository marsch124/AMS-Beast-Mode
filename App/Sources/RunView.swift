import SwiftUI
import BeastCore

/// A Beast Mode that is running: one task, one big clock in a toothed ring, what comes next, and Done.
struct RunView: View {
    @EnvironmentObject private var runs: RunCenter
    @State private var askStop = false
    @State private var wasOver = false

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
                Button { runs.showing = false } label: { Label("Lists", systemImage: "chevron.down").font(.subheadline.weight(.heavy)) }
                    .buttonStyle(.plain).foregroundStyle(Look.soft).accessibilityIdentifier("runToLists")
                Spacer()
                Button { askStop = true } label: { Label("End", systemImage: "stop.fill").font(.subheadline.weight(.heavy)) }
                    .buttonStyle(.plain).foregroundStyle(Look.maroon).accessibilityIdentifier("runEnd")
            }
            Text("\(run.listName) · TASK \(run.index + 1) OF \(run.steps.count)").font(Look.heavy(18)).textCase(.uppercase)
                .foregroundStyle(Look.ochre).lineLimit(1).minimumScaleFactor(0.6).accessibilityIdentifier("runHeading")
            // One block per task: done = moss, skipped = ochre, the one that is on = the list's colour, to come = fur.
            HStack(spacing: 4) {
                ForEach(Array(run.steps.enumerated()), id: \.offset) { i, s in
                    RoundedRectangle(cornerRadius: 2).frame(height: 8)
                        .foregroundStyle(i == run.index ? (over ? Look.over : Look.orange) : s.outcome == .done ? Look.moss : s.outcome == .skipped ? Look.skipped : Look.fur.opacity(0.45))
                }
            }
            Spacer(minLength: 0)
            ring(run, now: now, paint: paint, over: over, left: left)
            Text(run.current?.name ?? "").font(Look.heavy(38)).textCase(.uppercase).foregroundStyle(over ? Look.over : Look.orange)
                .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.5).accessibilityIdentifier("runTask")
            Spacer(minLength: 0)
            info(run, now: now)
            buttons(run, paint: paint, over: over)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(maxWidth: 520).frame(maxWidth: .infinity)
        // A buzz the moment the task's time is up (the sound comes from the alarm itself).
        .sensoryFeedback(.warning, trigger: over)
        .sensoryFeedback(.impact(weight: .heavy), trigger: run.index)
    }

    private func ring(_ run: ActiveRun, now: Date, paint: Paint, over: Bool, left: Int) -> some View {
        let teeth = StrokeStyle(lineWidth: 16, dash: [7, 7])
        return ZStack {
            Circle().stroke(Look.fur.opacity(0.45), style: teeth)
            // The teeth that are left; they go dark one by one.
            Circle().trim(from: 0, to: over ? 1 : 1 - run.fraction(now))
                .stroke(over ? Look.over : Look.orange, style: teeth).rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.5), value: run.fraction(now))
            Circle().fill(Look.card).padding(14)
            VStack(spacing: 0) {
                Text(run.isPaused ? "PAUSED" : over ? "OVER TIME" : "LEFT").beastHeading(over ? Look.over : Look.soft)
                Text((over ? "+" : "") + ActiveRun.clock(left)).font(Look.heavy(72)).monospacedDigit()
                    .foregroundStyle(over ? Look.over : Look.text).opacity(run.isPaused ? 0.5 : 1)
                    .contentTransition(.numericText(countsDown: !over)).lineLimit(1).minimumScaleFactor(0.5)
                    .accessibilityIdentifier("runClock")
                Text("of \((run.current?.plannedSeconds ?? 0) / 60) min").font(.footnote.weight(.bold)).foregroundStyle(Look.soft)
            }.padding(.horizontal, 30)
        }
        .frame(maxWidth: 290, maxHeight: 290).aspectRatio(1, contentMode: .fit)
    }

    private func info(_ run: ActiveRun, now: Date) -> some View {
        let late = run.lateMinutes(now)
        return VStack(alignment: .leading, spacing: 2) {
            if let next = run.next {
                Label("Next: \(next.name) · \(next.plannedSeconds / 60) min", systemImage: "arrow.turn.down.right").foregroundStyle(Look.moss)
            } else {
                Label("Last task", systemImage: "flag.checkered").foregroundStyle(Look.moss)
            }
            Label("Ends \(clockTime(run.projectedEnd(now)))" + (late > 0 ? " · \(late) min late" : late < 0 ? " · \(-late) min early" : " · on time"),
                  systemImage: "clock.fill").foregroundStyle(Look.soft)
        }
        .font(.subheadline.weight(.bold)).lineLimit(1).minimumScaleFactor(0.7)
        .beastCard(pad: 8).accessibilityIdentifier("runInfo")
    }

    private func buttons(_ run: ActiveRun, paint: Paint, over: Bool) -> some View {
        VStack(spacing: 6) {
            Button { runs.done() } label: { HStack(spacing: 8) { Image(systemName: "checkmark"); Text("DONE"); KeyHint(key: "↩") } }
                .buttonStyle(SlabButton(Paint.of(1), size: 36, height: 58))
                .keyboardShortcut(.defaultAction).accessibilityIdentifier("runDone")
            HStack(spacing: 6) {
                Button { runs.pauseOrResume() } label: {
                    HStack(spacing: 5) { Image(systemName: run.isPaused ? "play.fill" : "pause.fill"); Text(run.isPaused ? "RESUME" : "PAUSE"); KeyHint(key: "P") }
                }.buttonStyle(SlabButton(Paint.of(3), size: 17, height: 38)).keyboardShortcut("p", modifiers: []).accessibilityIdentifier("runPause")
                Button { runs.addFive() } label: { HStack(spacing: 5) { Image(systemName: "plus"); Text("5 MIN"); KeyHint(key: "5") } }
                    .buttonStyle(SlabButton(Paint.of(5), size: 17, height: 38)).keyboardShortcut("5", modifiers: []).accessibilityIdentifier("runAddFive")
                Button { runs.skip() } label: { HStack(spacing: 5) { Image(systemName: "forward.end.fill"); Text("SKIP"); KeyHint(key: "S") } }
                    .buttonStyle(SlabButton(Paint.of(2), size: 17, height: 38)).keyboardShortcut("s", modifiers: []).accessibilityIdentifier("runSkip")
            }
        }
    }
}
