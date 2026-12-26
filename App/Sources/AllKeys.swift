import SwiftUI
import AMSKeys
#if os(macOS)
import AppKit
#endif

/// The keys of this app, shown in the All keys window (⇧⌘?). The keys are fixed, so the window has no Settings button.
enum AllKeysList {
    static var groups: [KeysGroup] {
        [
            KeysGroup(title: "Lists", rows: [
                KeysRow(id: "newList", symbol: "plus", title: "New list", key: "⌘N"),
                KeysRow(id: "settings", symbol: "gearshape", title: "Settings", key: "⌘,"),
                KeysRow(id: "keys", symbol: "keyboard", title: "All keys", key: "⇧⌘?"),
            ]),
            KeysGroup(title: "In a list", rows: [
                KeysRow(id: "save", symbol: "checkmark", title: "Save", key: "⌘S"),
                KeysRow(id: "cancel", symbol: "xmark", title: "Cancel", key: "esc"),
            ]),
            KeysGroup(title: "In a running Beast Mode", rows: [
                KeysRow(id: "runDone", symbol: "checkmark", title: "Done: tick the task", key: "↩"),
                KeysRow(id: "runPause", symbol: "pause.fill", title: "Pause or resume", key: "P"),
                KeysRow(id: "runMinute", symbol: "plus", title: "One more minute", key: "1"),
                KeysRow(id: "runParagon", symbol: "tray.and.arrow.down.fill", title: "Write a note to PARAGON", key: "N"),
                KeysRow(id: "runSkip", symbol: "forward.end.fill", title: "Skip the task", key: "S"),
                KeysRow(id: "runMusicOff", symbol: "speaker.slash.fill", title: "Music off, or on again (Spotify, this run)", key: "O"),
                KeysRow(id: "runNextSong", symbol: "forward.fill", title: "Next song (while the song line shows)", key: "M"),
            ]),
            KeysGroup(title: "When it is over", rows: [
                KeysRow(id: "summaryDone", symbol: "checkmark", title: "Done", key: "↩"),
            ]),
            KeysGroup(title: "Log and Settings", rows: [
                KeysRow(id: "close", symbol: "xmark", title: "Close", key: "esc"),
            ]),
        ]
    }
}

/// The shared All keys window (AMS-Keys), the same in every AMS app.
struct AllKeysSheet: View {
    @Binding var isShown: Bool
    @State private var how = false

    var body: some View {
        KeysWindow(groups: AllKeysList.groups, tint: Look.rust, openHelp: { how = true }, done: { isShown = false })
            #if !os(macOS)
            .presentationSizing(.page)
            #endif
            .sheet(isPresented: $how) { GuideView() }
    }
}

/// Listens for `.showKeys` (the Help menu, ⇧⌘?, the Settings row) and shows the All keys window.
private struct AllKeysHost: ViewModifier {
    @EnvironmentObject private var runs: RunCenter
    @State private var shown = false
    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $shown) { AllKeysSheet(isShown: $shown) }
            .onChange(of: shown) { _, open in runs.keysOpen = open }
            .onReceive(NotificationCenter.default.publisher(for: .beastClosePages)) { _ in shown = false }
            .modifier(AllKeysKeyCatcher())
            .onReceive(NotificationCenter.default.publisher(for: .showKeys)) { _ in shown = true }
    }
}

extension View {
    /// Attach ONCE, high up (on `RootView`'s content): the All keys window then opens whenever `.showKeys` is posted.
    func allKeysWindow() -> some View { modifier(AllKeysHost()) }
}

/// ⇧⌘? opens the All keys window. macOS keeps ⇧⌘? for its own "open the Help menu" and takes it before a menu item
/// is asked, so on the Mac the key is caught here, ahead of the menus.
struct AllKeysKeyCatcher: ViewModifier {
    #if os(macOS)
    @State private var monitor: Any?
    #endif

    func body(content: Content) -> some View {
        #if os(macOS)
        content
            .onAppear {
                guard monitor == nil else { return }
                monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                    let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting(.capsLock)
                    let key = event.charactersIgnoringModifiers
                    if flags == [.command, .shift], key == "?" || key == "/" {
                        NotificationCenter.default.post(name: .showKeys, object: nil)
                        // The Mac also opens its Help menu for ⇧⌘?; close it again so it does not take the window's keys.
                        for delay in [0.0, 0.05, 0.2] {
                            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { NSApp.helpMenu?.cancelTracking(); NSApp.mainMenu?.cancelTracking() }
                        }
                        return nil
                    }
                    return event
                }
            }
            .onDisappear { if let monitor { NSEvent.removeMonitor(monitor) }; monitor = nil }
        #else
        content
        #endif
    }
}
