import SwiftUI
import BeastCore

@main
struct BeastModeApp: App {
    @StateObject private var store: Store
    @StateObject private var runs: RunCenter
    @Environment(\.scenePhase) private var phase

    init() {
        #if DEBUG
        StoreDrill.runIfAsked()     // "-storeDrill:<result file>": runs the saving code against real files, then quits
        #endif
        let s = Store()
        let center = RunCenter(store: s)
        _store = StateObject(wrappedValue: s)
        _runs = StateObject(wrappedValue: center)
        AppHandles.store = s; AppHandles.runs = center
        Reminders.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(runs)
                .tint(Look.rust)
                // Pictures only: "-night" or "-day" fixes the look.
                .preferredColorScheme(RunMode.isUITest ? (RunMode.has("night") ? .dark : RunMode.has("day") ? .light : nil) : nil)
                .onAppear {
                    // Whenever the lists change (here or on another device): plan the reminders anew.
                    let center = runs
                    store.didChange = { center.replan(); BeastShortcuts.updateAppShortcutParameters() }   // 0.7: Siri learns the list names
                    runs.replan(); BeastShortcuts.updateAppShortcutParameters(); IntentDoor.screenIsReady(); store.upkeep()   // 0.7: a "Start a list" that opened the app
                }
                .onChange(of: phase) { _, p in
                    // Coming back to the app: fetch what another device saved. Leaving it: write at once.
                    if p == .active { store.syncNow(); runs.replan(); Music.shared.appActive(); store.upkeep() }
                    else if p == .background { store.saveNow(); Music.shared.appAway() }
                }
                #if os(macOS)
                .frame(minWidth: 420, minHeight: 560)
                .onAppear { // test-run-only: "-windowSize:1100x760"
                    if let v = RunMode.value("windowSize"), RunMode.isUITest { let p = v.split(separator: "x").compactMap { Double($0) }
                        if p.count == 2 { DispatchQueue.main.async { NSApp.windows.first?.setContentSize(NSSize(width: p[0], height: p[1])) } } }
                }
                #endif
        }
        #if os(macOS)
        .defaultSize(width: 900, height: 720)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New List") { NotificationCenter.default.post(name: .beastNewList, object: nil) }.keyboardShortcut("n")
            }
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") { NotificationCenter.default.post(name: .beastShowSettings, object: nil) }.keyboardShortcut(",")
            }
            CommandGroup(replacing: .help) {
                Button("How It Works") { NotificationCenter.default.post(name: .beastShowGuide, object: nil) }
                Button("All Keys") { NotificationCenter.default.post(name: .showKeys, object: nil) }.keyboardShortcut("?", modifiers: [.command, .shift])
            }
        }
        #endif
    }
}

extension Notification.Name {
    static let beastNewList = Notification.Name("beastNewList")
    static let beastShowSettings = Notification.Name("beastShowSettings")
    static let beastShowGuide = Notification.Name("beastShowGuide")
    static let showKeys = Notification.Name("showKeys")
    /// A tapped reminder goes on: pages where nothing is typed close.
    static let beastClosePages = Notification.Name("beastClosePages")
}

/// The wild splash first, then the lists; the running clock and the summary lie on top when there is one.
struct RootView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var runs: RunCenter
    @State private var splash = Splash.wanted

    var body: some View {
        ZStack {
            ListsPage()
            if runs.showing, runs.run != nil {
                RunView().transition(.move(edge: .bottom))
            }
            if let record = runs.finished {
                SummaryView(record: record).transition(.opacity)
            }
            if splash {
                Splash { withAnimation(.easeIn(duration: 0.25)) { splash = false }; BeastPeek.shared.appOpened() }
                    .transition(.opacity)
                    .zIndex(10)
            }
            // 0.7: the beast that pops up now and then, over everything but the opening screen.
            BeastPeekLayer().zIndex(5).allowsHitTesting(false)
        }
        .animation(.snappy(duration: 0.25), value: runs.showing)
        .animation(.snappy(duration: 0.25), value: runs.finished?.id)
        .storeBanners(store)
        .allKeysWindow()
        .onReceive(NotificationCenter.default.publisher(for: .beastStartList)) { note in
            // "Tap to start": the list starts at once (unless another one is running — then that one shows).
            guard let id = note.object as? UUID else { return }
            // 0.11.2: a page where he types is closed by him first; other pages close by themselves.
            runs.whenPageCloses(isStart: true) {
                if let list = store.lists.first(where: { $0.id == id }) { runs.finished = nil; runs.start(list) }
                else { store.say(store.whyNotThere(id)) }   // 0.8: a reminder of a list archived or removed meanwhile says so
            }
        }
        .onOpenURL { url in
            // 0.8: amsbeastmode://spotify-callback is Spotify's answer after it started a playlist — before anything else.
            if Music.shared.handle(url) { return }
            // A list from a friend (".beastlist"). Other links are left alone.
            guard url.isFileURL, url.pathExtension.lowercased() == "beastlist" else { return }
            guard let received = ListInbox.read(url) else { store.say("That file is not a Beast Mode list."); return }
            if (runs.showing && runs.run != nil) || runs.finished != nil {
                store.say("Close the open list first, then open the file again."); return
            }
            ListInbox.pending = received
            NotificationCenter.default.post(name: .beastDraftArrived, object: received)
        }
        .onReceive(NotificationCenter.default.publisher(for: .beastOpenRun)) { _ in
            runs.whenPageCloses { if runs.run != nil { runs.showing = true } else { store.say("That Beast Mode is over.") } }
        }
        // A reminder tapped while the app was closed: now the screens can hear it.
        .onAppear { Reminders.shared.screenIsReady(); if !splash { BeastPeek.shared.appOpened() } }
    }
}
