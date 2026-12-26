import SwiftUI
import UserNotifications
import BeastCore

/// Settings, opened as a sheet from the front page: help, reminders, iCloud, safety copies, about.
struct SettingsView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var showGuide = false
    @State private var showNews = false
    @State private var showLog = false
    @State private var showShouts = false
    @State private var notifications: UNAuthorizationStatus?

    var body: some View {
        SheetPage(title: "Settings", id: "settings") {
            helpCard
            remindersCard
            shoutCard
            volumeCard
            beastCard
            nodCard
            SettingsICloudCard()
            SettingsCopiesCard()
            aboutCard
        }
        .sheet(isPresented: $showGuide) { GuideView() }
        .sheet(isPresented: $showNews) { WhatsNewView() }
        .sheet(isPresented: $showLog) { HistoryView() }
        .sheet(isPresented: $showShouts) { ShoutsEditor() }
        .onAppear { if RunMode.openKey == "settings", RunMode.showKey == "shouts" { showShouts = true } }   // pictures: "-open:settings -show:shouts"
        .task { await refreshNotifications() }
    }

    // MARK: Help

    private var helpCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button { showLog = true } label: {
                SettingsRow(symbol: "list.bullet.clipboard.fill", fill: Paint.of(1).fill, ink: Paint.of(1).ink, title: "Log", sub: "Every finished Beast Mode, newest first", chevron: true)
            }.buttonStyle(.plain).accessibilityIdentifier("openLog")
            Text("Help").beastHeading(Look.rust)
            Button { showGuide = true } label: {
                SettingsRow(symbol: "questionmark", fill: Paint.of(5).fill, ink: Paint.of(5).ink, title: "How it works", sub: "A short guide with pictures", chevron: true)
            }.buttonStyle(.plain).accessibilityIdentifier("settings.guide")
            Button { showNews = true } label: {
                SettingsRow(symbol: "sparkles", fill: Look.ochre, ink: Look.soot, title: "What's new", sub: "Every version, newest first", chevron: true)
            }.buttonStyle(.plain).accessibilityIdentifier("settings.whatsnew")
            #if os(macOS)
            Button {
                // The keys window sits on the front page, so Settings closes first.
                dismiss()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { NotificationCenter.default.post(name: .showKeys, object: nil) }
            } label: {
                SettingsRow(symbol: "command", fill: Paint.of(6).fill, ink: Paint.of(6).ink, title: "All keys", sub: "Every key of the app, with a search", chevron: true)
            }.buttonStyle(.plain).accessibilityIdentifier("settings.keys")
            #endif
        }.beastCard()
    }

    // MARK: Reminders

    private var remindersText: (title: String, sub: String) {
        switch notifications {
        case .authorized, .provisional, .ephemeral:
            return ("Reminders are allowed", "A list with a start time reminds you 10 minutes before and at its start.")
        case .denied:
            return ("Reminders are off", "Allow them for this app in the system settings, under Notifications.")
        default:
            return ("Not asked yet", "Allow reminders so your lists can call you.")
        }
    }

    private var remindersCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Reminders").beastHeading(Look.ochre)
            SettingsRow(symbol: "bell.fill", fill: Look.ochre, ink: Look.soot, title: remindersText.title, sub: remindersText.sub, chevron: false)
                .accessibilityIdentifier("settings.remindersState")
            Button {
                Task {
                    let ok = await Reminders.shared.ask()
                    if ok { AppHandles.runs?.replan() }   // what was refused before is planned now
                    await refreshNotifications()
                    store.say(ok ? "Reminders are allowed." : "Reminders are not allowed. You can allow them in the system settings, under Notifications.")
                }
            } label: { Label("ALLOW REMINDERS", systemImage: "bell.badge.fill") }
                .buttonStyle(SlabButton(Paint.of(3), size: 17, height: 38)).accessibilityIdentifier("settings.allowReminders")
        }.beastCard()
    }

    @AppStorage(Shout.settingKey) private var shoutQuotes = true
    @AppStorage(Shout.happyKey) private var happyTones = true
    @AppStorage(Prefs.callOutsKey) private var callOuts = true
    @AppStorage(Prefs.voiceCommandsKey) private var voiceCommands = true
    @AppStorage(Prefs.beastPopsKey) private var beastPops = true
    private var shoutCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Voice").beastHeading(Look.ochre)
            HStack(spacing: 8) {
                IconSquare(symbol: "speaker.wave.3.fill", fill: Look.ochre, ink: Look.soot)
                Toggle(isOn: $shoutQuotes) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Shout at each task").font(.body.weight(.bold)).foregroundStyle(Look.text)
                        Text("As each task starts: its name, then a quote, then a short beep.").font(.caption).foregroundStyle(Look.soft)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.tint(Look.ochre).toggleStyle(.switch).accessibilityIdentifier("settings.shout")
            }
            // 0.7: his own shouts.
            Button { showShouts = true } label: {
                HStack(spacing: 8) {
                    IconSquare(symbol: "text.bubble.fill", fill: Look.ochre, ink: Look.soot)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Your shouts").font(.body.weight(.bold)).foregroundStyle(Look.text)
                        Text("Add, change or remove what the voice shouts.").font(.caption).foregroundStyle(Look.soft)
                    }
                    Spacer(minLength: 4)
                    Text("\((store.data.settings.shouts ?? QuoteBag.quotes).count)").font(.body.weight(.heavy)).foregroundStyle(Look.ochre)
                    Image(systemName: "chevron.right").font(.subheadline.weight(.heavy)).foregroundStyle(Look.ochre)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("settings.shouts")
            HStack(spacing: 8) {
                IconSquare(symbol: "music.note", fill: Look.ochre, ink: Look.soot)
                Toggle(isOn: $happyTones) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Happy tones at the end").font(.body.weight(.bold)).foregroundStyle(Look.text)
                        Text("Four rising notes when the whole list is done.").font(.caption).foregroundStyle(Look.soft)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.tint(Look.ochre).toggleStyle(.switch).accessibilityIdentifier("settings.happy")
            }
            HStack(spacing: 8) {
                IconSquare(symbol: "megaphone.fill", fill: Look.ochre, ink: Look.soot)
                Toggle(isOn: $callOuts) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Call-outs").font(.body.weight(.bold)).foregroundStyle(Look.text)
                        Text("The voice says \u{201C}Halfway\u{201D} and \u{201C}One minute left\u{201D}.").font(.caption).foregroundStyle(Look.soft)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.tint(Look.ochre).toggleStyle(.switch).accessibilityIdentifier("settings.callOuts")
            }
            HStack(spacing: 8) {
                IconSquare(symbol: "mic.fill", fill: Look.ochre, ink: Look.soot)
                Toggle(isOn: $voiceCommands) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Voice commands").font(.body.weight(.bold)).foregroundStyle(Look.text)
                        Text("While a list runs, say \u{201C}Beast, done\u{201D}, \u{201C}Beast, skip\u{201D} or \u{201C}Beast, one more minute\u{201D}. Asks for the microphone the first time.").font(.caption).foregroundStyle(Look.soft)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.tint(Look.ochre).toggleStyle(.switch).accessibilityIdentifier("settings.voiceCommands")
            }
        }.beastCard()
    }

    @AppStorage(Prefs.voiceVolumeKey) private var volumeVoice = 1.0
    @AppStorage(Prefs.tonesVolumeKey) private var volumeTones = 1.0
    @AppStorage(Prefs.soundVolumeKey) private var volumeSound = 1.0
    /// 0.7 (the owner's wish): one loudness for each kind of sound the app makes.
    private var volumeCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Volume").beastHeading(Look.blue)
            volumeRow("Voice", "Shouts and call-outs.", "speaker.wave.3.fill", $volumeVoice, "voice")
            volumeRow("Tones", "The beeps and the happy tones.", "music.note", $volumeTones, "tones")
            volumeRow("Background sound", "Rain, drums, clock or heartbeat.", "waveform", $volumeSound, "sound")
            Text("Your own music is set with the volume buttons, as always.").font(.caption).foregroundStyle(Look.soft)
        }.beastCard()
    }

    private func volumeRow(_ title: String, _ sub: String, _ symbol: String, _ value: Binding<Double>, _ id: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                IconSquare(symbol: symbol, fill: Look.blue, ink: Look.ivory)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(.body.weight(.bold)).foregroundStyle(Look.text)
                    Text(sub).font(.caption).foregroundStyle(Look.soft)
                }
                Spacer(minLength: 4)
                Text(value.wrappedValue < 0.005 ? "Off" : "\(Int((value.wrappedValue * 100).rounded())) %")
                    .font(.body.weight(.heavy)).monospacedDigit().foregroundStyle(Look.blue).accessibilityIdentifier("settings.volume.\(id).value")
            }
            Slider(value: value, in: 0...1, step: 0.05).tint(Look.blue).accessibilityLabel("\(title) volume").accessibilityIdentifier("settings.volume.\(id)")
        }
    }

    private var beastCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("The beast").beastHeading(Look.orange)
            HStack(spacing: 8) {
                IconSquare(symbol: "pawprint.fill", fill: Look.orange, ink: Look.soot)
                Toggle(isOn: $beastPops) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("The beast pops up").font(.body.weight(.bold)).foregroundStyle(Look.text)
                        Text("Now and then: a nod after a task, a yawn on a long pause, a roar at the end.").font(.caption).foregroundStyle(Look.soft)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.tint(Look.orange).toggleStyle(.switch).accessibilityIdentifier("settings.beastPops")
            }
        }.beastCard()
    }

    @AppStorage(HeadNod.settingKey) private var nodIsDone = true
    private var nodCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("AirPods").beastHeading(Paint.of(5).fill)
            HStack(spacing: 8) {
                IconSquare(symbol: "airpods", fill: Paint.of(5).fill, ink: Paint.of(5).ink)
                Toggle(isOn: $nodIsDone) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Nod twice = Done").font(.body.weight(.bold)).foregroundStyle(Look.text)
                        Text("With AirPods on, a double nod ticks the running task. Asks for Motion the first time.").font(.caption).foregroundStyle(Look.soft)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.tint(Paint.of(5).fill).toggleStyle(.switch).accessibilityIdentifier("settings.nod")
            }
        }.beastCard()
    }

    private func refreshNotifications() async {
        notifications = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    // MARK: About

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("About").beastHeading(Look.maroon)
            SettingsRow(symbol: "info", fill: Look.maroon, ink: Look.ivory, title: "AMS Beast Mode", sub: AppVersion.text, chevron: false)
                .accessibilityIdentifier("settings.version")
        }.beastCard()
    }
}

/// One row: a large icon in a full-colour square, a title, a line under it.
struct SettingsRow: View {
    let symbol: String
    let fill: Color
    let ink: Color
    let title: String
    let sub: String
    var chevron = false
    var body: some View {
        HStack(spacing: 8) {
            IconSquare(symbol: symbol, fill: fill, ink: ink, side: 36)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.body.weight(.bold)).foregroundStyle(Look.text)
                Text(sub).font(.caption).foregroundStyle(Look.soft).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if chevron { Image(systemName: "chevron.right").font(.subheadline.weight(.heavy)).foregroundStyle(Look.soft) }
        }
        .frame(minHeight: 40).contentShape(Rectangle())
    }
}

// MARK: - iCloud

struct SettingsICloudCard: View {
    @EnvironmentObject private var store: Store
    private let storm = Paint.of(5)

    private var state: String {
        if let p = store.saveProblem { return "Not saved: \(p)" }
        switch store.fileState {
        case .looking: return "Looking for your lists in iCloud"
        case .waiting: return "Waiting for iCloud"
        case .damaged: return "The shared file could not be read"
        case .ready: return store.cloudState.isEmpty ? "Saved" : store.cloudState
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("iCloud").beastHeading(storm.fill)
            HStack(alignment: .top, spacing: 8) {
                IconSquare(symbol: "icloud.fill", fill: storm.fill, ink: storm.ink, side: 36)
                VStack(alignment: .leading, spacing: 3) {
                    fact("Kept in", store.syncPlace).accessibilityIdentifier("settings.place")
                    fact("State", state).accessibilityIdentifier("settings.state")
                    if let t = store.lastSynced { fact("Last synced", dayAndTime(t)) }
                    if store.conflictsMerged > 0 { fact("Joined from two devices", "\(store.conflictsMerged)") }
                }
                Spacer(minLength: 0)
            }
            if let n = store.storageNotice, store.fileState != .ready { Text(n).font(.caption).foregroundStyle(Look.soft) }
            Button { store.syncNow() } label: { Label(store.syncing ? "SYNCING …" : "SYNC NOW", systemImage: "arrow.triangle.2.circlepath") }
                .buttonStyle(SlabButton(storm, size: 17, height: 38)).disabled(store.syncing).accessibilityIdentifier("settings.sync")
        }
        .beastCard()
        .onAppear { store.refreshCloudState() }
    }

    private func fact(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label).font(.caption.weight(.heavy)).textCase(.uppercase).foregroundStyle(Look.soft)
            Text(value).font(.subheadline.weight(.semibold)).foregroundStyle(Look.text).fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Safety copies

struct SettingsCopiesCard: View {
    @EnvironmentObject private var store: Store
    @State private var contents: [String: String] = [:]
    @State private var showAll = false
    @State private var putBack: URL?

    private var shown: [URL] { showAll ? store.safetyCopies : Array(store.safetyCopies.prefix(8)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Safety copies").beastHeading(Look.moss)
            HStack(alignment: .top, spacing: 8) {
                IconSquare(symbol: "externaldrive.fill", fill: Look.moss, ink: Paint.of(2).ink, side: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text("A copy of all your lists and the log is made every day, and before anything is put back.").font(.caption).foregroundStyle(Look.soft)
                    if let t = store.data.settings.lastRestoreProofAt {
                        Text("Last proof that a copy can be read: \(dayAndTime(t))").font(.caption.weight(.semibold)).foregroundStyle(Look.text)
                    }
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 6) {
                Button {
                    store.say(store.writeCopy() ? "A copy is made." : "The copy could not be made.")
                } label: { Label("MAKE A COPY", systemImage: "plus.square.on.square") }
                    .buttonStyle(SlabButton(Paint.of(2), size: 15, height: 36)).accessibilityIdentifier("settings.copy")
                Button {
                    store.say(store.proveRestore() ? "Proved: a copy was written, read back and matches your lists." : "The proof failed. Nothing was changed.")
                } label: { Label("PROVE A COPY", systemImage: "checkmark.shield.fill") }
                    .buttonStyle(SlabButton(Paint.of(5), size: 15, height: 36)).accessibilityIdentifier("settings.prove")
            }
            if shown.isEmpty { Text("No copy yet. Make one with the button above.").font(.subheadline).foregroundStyle(Look.soft) }
            ForEach(shown, id: \.path) { url in copyRow(url) }
            if store.safetyCopies.count > 8 {
                Button(showAll ? "Show fewer copies" : "Show all \(store.safetyCopies.count) copies") { showAll.toggle() }
                    .buttonStyle(.plain).font(.subheadline.weight(.heavy)).foregroundStyle(Look.moss)
            }
        }
        .beastCard()
        .accessibilityIdentifier("settings.copies")
        .task(id: shown.map(\.path)) { await read() }
        .onAppear { store.refreshCopies() }
        .confirmationDialog("Put your lists back as they were in this copy?", isPresented: Binding(get: { putBack != nil }, set: { if !$0 { putBack = nil } }), titleVisibility: .visible) {
            Button("Put back") { if let u = putBack { _ = store.restore(from: u) }; putBack = nil }
            Button("Cancel", role: .cancel) { putBack = nil }
        } message: {
            Text("First a copy of now is kept, named \"Before putting back\". Then everything goes back to how it was in this copy. Lists and Beast Modes you made after the copy are taken out; they stay in that kept copy.")
        }
    }

    private func copyRow(_ url: URL) -> some View {
        let look = Self.look(url)
        return HStack(alignment: .top, spacing: 8) {
            IconSquare(symbol: look.symbol, fill: look.fill, ink: look.ink, side: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(Self.title(url)).font(.subheadline.weight(.bold)).foregroundStyle(Look.text)
                Text(when(url)).font(.caption).foregroundStyle(Look.soft)
                Text(contents[url.path] ?? "Reading …").font(.caption).foregroundStyle(Look.soft)
                Button("Put back from this copy") { putBack = url }
                    .buttonStyle(.plain).font(.caption.weight(.heavy)).foregroundStyle(Look.rust).padding(.top, 2)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .contain)
    }

    /// What each copy holds, read once per copy for as long as the app runs (a copy never changes).
    private static var known: [String: String] = [:]

    private func read() async {
        for u in shown where contents[u.path] == nil {
            let key = u.path + "|" + (Store.signature(u) ?? "")
            if let text = Self.known[key] { contents[u.path] = text; continue }
            if Task.isCancelled { return }
            let text: String = await Task.detached(priority: .utility) {
                guard let d = (try? Data(contentsOf: u)).flatMap({ try? JSONDecoder.app.decode(AppData.self, from: $0) }) else { return "Could not be read" }
                let c = d.counts
                let l = c["lists"] ?? 0, r = c["runs"] ?? 0
                return "\(l) \(l == 1 ? "list" : "lists"), \(r) \(r == 1 ? "Beast Mode" : "Beast Modes")"
            }.value
            Self.known[key] = text
            contents[u.path] = text
        }
    }

    static func title(_ u: URL) -> String {
        let n = u.deletingPathExtension().lastPathComponent
        if n.hasPrefix("Daily") { return "Daily copy" }
        if n.hasPrefix("Before putting back") { return "Kept before putting back" }
        if n.hasPrefix("Proof") { return "Proof copy" }
        if n.hasPrefix("Saved without iCloud") { return "Saved without iCloud" }
        if n.hasPrefix("Could not be read") { return "File that could not be read" }
        return "Copy made by hand"
    }

    private static func look(_ u: URL) -> (symbol: String, fill: Color, ink: Color) {
        switch title(u) {
        case "Daily copy": ("calendar.badge.clock", Paint.of(5).fill, Paint.of(5).ink)
        case "Kept before putting back": ("arrow.uturn.backward", Look.orange, Look.soot)
        case "Proof copy": ("checkmark.shield.fill", Look.moss, Paint.of(2).ink)
        case "Saved without iCloud": ("icloud.slash.fill", Paint.of(6).fill, Paint.of(6).ink)
        case "File that could not be read": ("exclamationmark.triangle.fill", Look.maroon, Look.ivory)
        default: ("hand.tap.fill", Look.ochre, Look.soot)
        }
    }

    private func when(_ u: URL) -> String {
        guard let d = store.mod(u) else { return u.lastPathComponent }
        return dayAndTime(d)
    }
}
