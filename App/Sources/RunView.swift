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
    @ObservedObject private var voice = VoiceCommands.shared
    @ObservedObject private var music = Music.shared

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { t in
            if let run = runs.run { content(run, now: t.date) } else { Look.page.ignoresSafeArea() }
        }
        .background(Look.page.ignoresSafeArea())
        .overlay { if askStop { endAsk } }
        .animation(.snappy(duration: 0.2), value: askStop)
    }

    /// 0.6.2: no words, only the app icon and two buttons (the owner's wish). End goes straight to the front page.
    private var endAsk: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea().onTapGesture { askStop = false }
            VStack(spacing: 14) {
                AppIconTile().frame(width: 104, height: 104).accessibilityLabel("End this Beast Mode?")
                HStack(spacing: 8) {
                    Button { askStop = false; runs.stop(showSummary: false) } label: { Label("END", systemImage: "stop.fill") }
                        .buttonStyle(SlabButton(Paint.of(4), size: 22, height: 56)).accessibilityIdentifier("endConfirm")
                    Button { askStop = false } label: { Label("CONTINUE", systemImage: "play.fill") }
                        .buttonStyle(SlabButton(Paint.of(2), size: 22, height: 56)).keyboardShortcut(.cancelAction).accessibilityIdentifier("endContinue")
                }
            }
            .padding(16).frame(maxWidth: 380)
            .background(Look.page, in: RoundedRectangle(cornerRadius: 22))
            .padding(20)
            .transition(.scale(scale: 0.9).combined(with: .opacity))
        }
        .accessibilityAddTraits(.isModal)
    }

    private func content(_ run: ActiveRun, now: Date) -> some View {
        let paint = Paint.of(run.paint)
        let over = run.isOver(now)
        let left = run.remaining(now)
        return VStack(spacing: 8) {
            // 0.6.2: the list's name and the task count much bigger and centred; End moved down to the buttons.
            VStack(spacing: 0) {
                Text(run.listName).font(Look.heavy(34)).textCase(.uppercase).foregroundStyle(Look.ochre)
                    .lineLimit(1).minimumScaleFactor(0.5).accessibilityIdentifier("runHeading")
                Text("TASK \(run.index + 1) OF \(run.steps.count)").font(Look.heavy(24)).foregroundStyle(Look.soft)
                    .accessibilityIdentifier("runCount")
                if run.isHard {   // 0.7: no Pause and no Skip — the lock always with its word
                    Label("HARD MODE", systemImage: "lock.fill").font(Look.heavy(14)).foregroundStyle(Look.maroon)
                        .accessibilityIdentifier("runHard")
                }
            }.frame(maxWidth: .infinity)
            // One block per task: done = moss, skipped = plum, the one that is on = orange, to come = grey.
            HStack(spacing: 4) {
                ForEach(Array(run.steps.enumerated()), id: \.offset) { i, s in
                    RoundedRectangle(cornerRadius: 2).frame(height: 8)
                        .foregroundStyle(i == run.index ? (over ? Look.over : Look.orange) : s.outcome == .done ? Look.moss : s.outcome == .skipped ? Look.skipped : Look.fur.opacity(0.45))
                }
            }
            // 0.6.1: the task's name at the top, right under the blocks (the owner's wish); it was under the clock.
            Text(run.current?.name ?? "").font(Look.heavy(38)).textCase(.uppercase).foregroundStyle(over ? Look.over : Look.orange)
                .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.5).accessibilityIdentifier("runTask")
                .frame(maxWidth: .infinity).padding(.top, 6)
            Spacer(minLength: 0)
            clock(run, now: now, over: over, left: left)
            Spacer(minLength: 0)
            buttons(run, paint: paint, over: over)
            musicLine
            info(run, now: now)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(maxWidth: 520).frame(maxWidth: .infinity)
        // A buzz the moment the task's time is up (the sound comes from the alarm itself).
        .sensoryFeedback(.warning, trigger: over)
        .sensoryFeedback(.impact(weight: .heavy), trigger: run.index)
        .sheet(isPresented: $showNote) { ParagonNote(list: run.listName, task: run.current?.name ?? "") }
        .onAppear { listen(run); if RunMode.openKey == "note" { showNote = true } }   // "-open:note": pictures only
        .onChange(of: run.isPaused) { _, _ in if let r = runs.run { listen(r) } }
        .onChange(of: showNote) { _, _ in if let r = runs.run { listen(r) } }
        .onChange(of: askStop) { _, _ in if let r = runs.run { listen(r) } }
        .disabled(askStop)   // Return must not press Done behind the End question
        .onChange(of: phase) { _, _ in if let r = runs.run { listen(r) } }
        .onDisappear { nod.stop(); voice.screen(allows: false) }
    }

    /// With AirPods on, a double nod is Done — only while the clock runs, the app is in front and no note is being typed.
    private func listen(_ run: ActiveRun) {
        if run.isPaused || showNote || askStop || phase != .active { nod.stop() } else { nod.start { runs.done() } }
        // 0.7: a run restored after the app was closed gets its background sound and call-outs back.
        BackgroundSound.shared.resume(run)
        Music.shared.resume(run)
        CallOuts.shared.resume(run)
        // 0.7: voice commands also while paused (for "Beast, continue"); with the screen dark only while the
        // background sound keeps the app awake. Never with the note or the End question open.
        // On the Mac only with the app in front (0.7 review).
        #if os(macOS)
        let awake = phase == .active
        #else
        let awake = phase == .active || BackgroundSound.shared.isLoopOn
        #endif
        voice.screen(allows: !showNote && !askStop && awake)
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

    /// 0.8: the list's Spotify music could not start, pause or play on — a plain line, and a small button to try again.
    @ViewBuilder private var musicLine: some View {
        if let problem = music.problem {
            HStack(spacing: 8) {
                Label(problem, systemImage: "music.note.list").font(.subheadline.weight(.semibold)).foregroundStyle(Look.text)
                    .lineLimit(2).minimumScaleFactor(0.8).frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("runMusicLine")
                if music.canRetry {
                    Button { music.retry() } label: { Label("Play music", systemImage: "play.fill") }
                        .buttonStyle(SlabButton(Paint.of(5), size: 15, height: 30)).fixedSize()
                        .accessibilityIdentifier("runMusicRetry")
                }
            }.beastCard(pad: 8)
        } else if music.isOff {
            // 0.11: the music was switched off for this run: one quiet line, and the way back.
            HStack(spacing: 8) {
                Label("Music is off for this run", systemImage: "speaker.slash.fill").font(.footnote.weight(.semibold)).foregroundStyle(Look.soft)
                    .lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity, alignment: .leading).accessibilityIdentifier("musicIsOff")
                Button { music.turnOn() } label: { HStack(spacing: 5) { Image(systemName: "music.note"); Text("Music on"); KeyHint(key: "O") } }
                    .buttonStyle(SlabButton(Paint.of(5), size: 15, height: 30)).fixedSize()
                    .keyboardShortcut("o", modifiers: []).accessibilityIdentifier("musicOn")
            }.padding(.leading, 8)
        } else if music.waitsForList {
            // Music on was pressed while the list is paused.
            Label("Music starts when the list goes on.", systemImage: "music.note").font(.footnote.weight(.semibold)).foregroundStyle(Look.soft)
                .lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 8)
                .accessibilityIdentifier("musicWaits")
        } else if let song = music.nowPlaying {
            // 0.9: what this run's Spotify music plays now — quiet and small; an error line always comes first.
            // 0.10: beside it a small Next song button (M on the Mac) — there only while the line is.
            // 0.11: and Music off (O) beside Next song. Three things do not fit one iPhone row, so the song has
            // its own line and the two buttons, equally wide, sit under it.
            VStack(alignment: .leading, spacing: 4) {
                Label(song, systemImage: "headphones").font(.footnote.weight(.semibold)).foregroundStyle(Look.soft)
                    .lineLimit(1).truncationMode(.tail).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 8)
                    .accessibilityLabel("Now playing: \(song)").accessibilityIdentifier("nowPlaying")
                HStack(spacing: 6) {
                    Button { music.nextSong() } label: { HStack(spacing: 5) { Image(systemName: "forward.fill"); Text("Next song"); KeyHint(key: "M") } }
                        .buttonStyle(SlabButton(Paint.of(5), size: 15, height: 30))
                        .keyboardShortcut("m", modifiers: []).accessibilityIdentifier("nextSong")
                    Button { music.turnOff() } label: { HStack(spacing: 5) { Image(systemName: "speaker.slash.fill"); Text("Music off"); KeyHint(key: "O") } }
                        .buttonStyle(SlabButton(Paint.of(3), size: 15, height: 30))
                        .keyboardShortcut("o", modifiers: []).accessibilityIdentifier("musicOff")
                }
            }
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
            switch voice.state {
            case .listening:
                Label(run.isHard ? "Say “Beast, done” or “Beast, one more minute”" : "Say “Beast, done”, “Beast, skip” or “Beast, one more minute”",
                      systemImage: "mic.fill").accessibilityIdentifier("runVoiceLine")
            case .notAllowed:
                Label("Voice commands need the microphone allowed for Beast Mode", systemImage: "mic.slash.fill").accessibilityIdentifier("runVoiceLine")
            case .stopped:
                Label("Voice commands stopped — tap Resume or Done to listen again", systemImage: "mic.slash.fill").accessibilityIdentifier("runVoiceLine")
            case .notOnDevice:
                Label("Voice commands don't work on this device", systemImage: "mic.slash.fill").accessibilityIdentifier("runVoiceLine")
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
            // 0.6.1: 1 MIN in its own wide row, much bigger (the owner's wish); it was one of four small buttons.
            Button { runs.addMinute() } label: { HStack(spacing: 10) { Image(systemName: "plus"); Text("1 MIN"); KeyHint(key: "1") } }
                .buttonStyle(SlabButton(Paint.of(5), size: 34, height: 70)).keyboardShortcut("1", modifiers: []).accessibilityIdentifier("runAddMinute")
            HStack(spacing: 6) {
                // 0.7 hard mode: no Pause and no Skip (not shown, so P and S do nothing); PARAGON and END share the row.
                if !run.isHard {
                    Button { runs.pauseOrResume() } label: { small(run.isPaused ? "play.fill" : "pause.fill", run.isPaused ? "RESUME" : "PAUSE", "P") }
                        .buttonStyle(SlabButton(Paint.of(3), size: 14, height: 54)).keyboardShortcut("p", modifiers: []).accessibilityIdentifier("runPause")
                    Button { runs.skip() } label: { small("forward.end.fill", "SKIP", "S") }
                        .buttonStyle(SlabButton(Paint.of(2), size: 14, height: 54)).keyboardShortcut("s", modifiers: []).accessibilityIdentifier("runSkip")
                }
                Button { showNote = true } label: { small("tray.and.arrow.down.fill", "PARAGON", "N") }
                    .buttonStyle(SlabButton(Paint.of(6), size: 14, height: 54)).keyboardShortcut("n", modifiers: []).accessibilityIdentifier("runParagon")
                Button { askStop = true } label: { small("stop.fill", "END", "E") }
                    .buttonStyle(SlabButton(Paint.of(4), size: 14, height: 54)).keyboardShortcut("e", modifiers: []).accessibilityIdentifier("runEnd")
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
    let list: String
    let task: String
    @State private var text = ""
    @FocusState private var typing: Bool

    #if os(macOS)
    static let group = "D24ENP83QQ.group.com.schabbauer.amspara"
    #else
    static let group = "group.com.schabbauer.amspara"
    #endif

    private var clean: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// 0.6.1: written straight into PARAGON's waiting list, so PARAGON does not open; the list and task go with it.
    /// Added at the end in one step, the same way AMS Seedboard does, so the two apps never write into each other.
    private func send() {
        guard !clean.isEmpty else { return }
        do {
            guard let folder = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.group) else { throw CocoaError(.fileNoSuchFile) }
            let url = folder.appendingPathComponent(ParagonLine.fileName)
            let data = try ParagonLine.data(note: clean, list: list, task: task, now: Date())
            let fd = open(url.path, O_WRONLY | O_APPEND | O_CREAT, 0o644)
            guard fd >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
            let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
            defer { try? handle.close() }
            try handle.write(contentsOf: data)
            store.say("Sent to PARAGON's Inbox. It is filed when PARAGON opens next.")
            dismiss()
        } catch {
            store.say("Not sent: PARAGON's Inbox could not be reached. Your words are still here.")
        }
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
            ReminderWaitsLine()
            HStack(spacing: 8) {
                IconSquare(symbol: "tray.and.arrow.down.fill", fill: Paint.of(6).fill, ink: Paint.of(6).ink)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Goes to PARAGON's Inbox; PARAGON stays closed. The clock runs on.").font(.subheadline).foregroundStyle(Look.soft)
                    Text("Added by itself: \(list) · \(task)").font(.subheadline.weight(.semibold)).foregroundStyle(Look.text)
                        .lineLimit(2).accessibilityIdentifier("noteFrom")
                }
            }
            TextEditor(text: $text).font(.body).foregroundStyle(Look.text).scrollContentBackground(.hidden)
                .frame(minHeight: 110).modifier(SeenBox())
                .overlay(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("What PARAGON should keep").font(.body).foregroundStyle(Look.soft)
                            .padding(.horizontal, 13).padding(.vertical, 5)
                            .allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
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
        .holdsReminders()
    }
}
