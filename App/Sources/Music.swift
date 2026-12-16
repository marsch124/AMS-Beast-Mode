import SwiftUI
import BeastCore
#if os(iOS)
import MediaPlayer
#endif

/// 0.7: the list's playlist starts with it, pauses with it and stops at the end.
/// iPhone: the system's music player (the Music app's own sound — the app's audio session is not touched).
/// Mac: the Music app, asked by AppleScript. Only a playlist THIS run started is ever paused or played again.
@MainActor
final class Music: RunListener {
    static let shared = Music()
    private init() {}

    /// The run that is running now (the latest runStarted), and the one whose music we started.
    private var currentRun: UUID?
    private var owned: UUID?
    private var wasPaused = false
    /// A run restored after a relaunch: its music is paused with it, but never started again by Resume (it may never have played).
    private var pauseOnly = false

    func runStarted(_ run: ActiveRun) {
        currentRun = run.id
        owned = nil
        wasPaused = false
        let name = (run.playlist ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !Prefs.quiet else { return }
        let id = run.id
        Task { @MainActor in
            let outcome = await MusicBox.play(name)
            switch outcome {
            case .playing: break
            case .notAllowed:
                AppHandles.store?.say("Beast Mode may not use your music. Allow it in the system's Settings, under Beast Mode.")
                return
            case .notFound:
                AppHandles.store?.say("The playlist “\(name)” was not found in the Music app.")
                return
            }
            if self.currentRun == id {
                self.owned = id
                // Paused (or ended) while the music was being found: follow suit at once.
                if let r = AppHandles.runs?.run, r.id == id, r.isPaused { self.wasPaused = true; MusicBox.pause() }
            } else {
                MusicBox.pause()   // the run is already over
            }
        }
    }

    /// The run screen is (back) on. A run restored after the app was closed: its playlist is taken as this app's
    /// music again (nothing is played), so Pause and End still control it. A run this launch started is left alone.
    func resume(_ run: ActiveRun) {
        guard !Prefs.quiet, currentRun != run.id else { return }
        currentRun = run.id
        let name = (run.playlist ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { owned = nil; return }
        owned = run.id
        wasPaused = run.isPaused
        pauseOnly = true
    }

    func runChanged(_ run: ActiveRun) {
        guard owned == run.id, run.isPaused != wasPaused else { return }   // +1 min changes nothing here
        wasPaused = run.isPaused
        if run.isPaused { MusicBox.pause() } else if !pauseOnly { MusicBox.resume() }
    }

    func runEnded(_ record: RunRecord, completed: Bool) {
        if currentRun == record.id { currentRun = nil }
        guard owned == record.id else { return }
        owned = nil
        MusicBox.pause()
    }
}

/// The few things the app does with music, per platform.
enum MusicBox {
    /// What asking for the owner's playlists came to.
    enum Lookup: Equatable { case names([String]), notAllowed, failed }
    /// What starting a playlist came to.
    enum Outcome: Equatable { case playing, notFound, notAllowed }

    /// Pictures and tests: invented names only; never a permission, never the Music app.
    static let invented = ["Morning power", "Deep focus", "Garage rock", "Slow Sunday"]

    #if os(macOS)
    /// All AppleScript runs one at a time, away from the main thread (the Music app can take seconds to answer).
    private static let queue = DispatchQueue(label: "beast.music.applescript")

    /// A name as an AppleScript string: data, never code.
    static func quoted(_ s: String) -> String {
        let inner = s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n").replacingOccurrences(of: "\r", with: "\\r")
        return "\"" + inner + "\""
    }

    /// The Mac's "control Music" question was answered No (errAEEventNotPermitted).
    static let notPermitted = -1743

    /// Runs a script on the queue; nil when it failed or was refused.
    private static func run(_ source: String) async -> NSAppleEventDescriptor? { await runTelling(source).result }

    /// Runs a script on the queue: the result, or the error number when it failed or was refused.
    private static func runTelling(_ source: String) async -> (result: NSAppleEventDescriptor?, error: Int?) {
        await withCheckedContinuation { (c: CheckedContinuation<(result: NSAppleEventDescriptor?, error: Int?), Never>) in
            queue.async {
                var error: NSDictionary?
                let result = NSAppleScript(source: source)?.executeAndReturnError(&error)
                if let error { c.resume(returning: (nil, (error[NSAppleScript.errorNumber] as? Int) ?? -1)) } else { c.resume(returning: (result, nil)) }
            }
        }
    }
    private static func fire(_ source: String) { Task { _ = await run(source) } }
    #endif

    /// The owner's playlists by name, sorted.
    @MainActor static func lookup() async -> Lookup {
        if Prefs.quiet { return .names(invented) }
        #if os(iOS)
        let status: MPMediaLibraryAuthorizationStatus = await withCheckedContinuation { c in
            MPMediaLibrary.requestAuthorization { c.resume(returning: $0) }
        }
        guard status == .authorized else { return .notAllowed }
        let names: [String] = await Task.detached {
            (MPMediaQuery.playlists().collections ?? []).compactMap { ($0 as? MPMediaPlaylist)?.name }
        }.value
        return .names(tidy(names))
        #else
        let asked = await runTelling("tell application \"Music\" to get name of every user playlist")
        if asked.error == notPermitted { return .notAllowed }
        guard let list = asked.result else { return .failed }
        var names: [String] = []
        if list.numberOfItems > 0 { for i in 1...list.numberOfItems { if let n = list.atIndex(i)?.stringValue { names.append(n) } } }
        else if let one = list.stringValue { names.append(one) }
        return .names(tidy(names))
        #endif
    }

    private static func tidy(_ names: [String]) -> [String] {
        Array(Set(names.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }))
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    /// Starts the playlist with this name, and says why when it cannot.
    @MainActor static func play(_ name: String) async -> Outcome {
        #if os(iOS)
        var status = MPMediaLibrary.authorizationStatus()
        if status == .notDetermined {
            status = await withCheckedContinuation { c in MPMediaLibrary.requestAuthorization { c.resume(returning: $0) } }
        }
        guard status == .authorized else { return .notAllowed }
        let found: Bool = await Task.detached { !(query(name).collections ?? []).isEmpty }.value
        guard found else { return .notFound }
        let player = MPMusicPlayerController.systemMusicPlayer
        player.setQueue(with: query(name))
        player.play()
        return .playing
        #else
        let n = quoted(name)
        let script = """
        tell application "Music"
            if not (exists user playlist \(n)) then return false
            play user playlist \(n)
            return true
        end tell
        """
        let r = await runTelling(script)
        if r.error == notPermitted { return .notAllowed }
        return r.result?.booleanValue == true ? .playing : .notFound
        #endif
    }

    #if os(iOS)
    nonisolated private static func query(_ name: String) -> MPMediaQuery {
        let q = MPMediaQuery.playlists()
        q.addFilterPredicate(MPMediaPropertyPredicate(value: name, forProperty: MPMediaPlaylistPropertyName, comparisonType: .equalTo))
        return q
    }
    #endif

    @MainActor static func pause() {
        #if os(iOS)
        MPMusicPlayerController.systemMusicPlayer.pause()
        #else
        fire("if application \"Music\" is running then tell application \"Music\" to pause")
        #endif
    }

    @MainActor static func resume() {
        #if os(iOS)
        MPMusicPlayerController.systemMusicPlayer.play()
        #else
        fire("if application \"Music\" is running then tell application \"Music\" to play")
        #endif
    }
}

/// The "Music" row of the list page: the chosen playlist; a tap opens the picker.
struct PlaylistRow: View {
    @Binding var playlist: String
    @State private var picking = false

    var body: some View {
        Button { picking = true } label: {
            HStack(spacing: 8) {
                IconSquare(symbol: "music.note.list", fill: Paint.of(6).fill, ink: Paint.of(6).ink)
                Text("Music").font(.body.weight(.bold)).foregroundStyle(Look.text)
                Spacer()
                Text(playlist.isEmpty ? "None" : playlist).font(.subheadline.weight(.heavy)).foregroundStyle(Look.soft).lineLimit(1)
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Look.soft)
            }.contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier("listPlaylist")
        .sheet(isPresented: $picking) { PlaylistPicker(playlist: $playlist) }
        .onAppear { if RunMode.showKey == "playlists" { picking = true } }   // pictures only
    }
}

/// Picks the playlist that starts with the list: None, or one of the owner's playlists.
struct PlaylistPicker: View {
    @Binding var playlist: String
    @Environment(\.dismiss) private var dismiss
    @State private var chosen = ""
    @State private var found: MusicBox.Lookup?

    private var names: [String] {
        guard case .names(let n) = found else { return playlist.isEmpty ? [] : [playlist] }
        return !playlist.isEmpty && !n.contains(playlist) ? [playlist] + n : n
    }

    private var problem: String? {
        switch found {
        case .notAllowed: return "Beast Mode may not see your music. Allow it in the system's Settings, under Beast Mode."
        case .failed: return "Beast Mode could not ask the Music app for your playlists."
        case .names(let n) where n.isEmpty: return "No playlists found in the Music app."
        default: return nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("playlistCancel")
                Spacer()
                Text("MUSIC").font(Look.heavy(24)).foregroundStyle(Look.text)
                Spacer()
                Button("Done") { playlist = chosen; dismiss() }.fontWeight(.heavy).accessibilityIdentifier("playlistDone")
            }
            .buttonStyle(.plain).foregroundStyle(Paint.of(6).fill).font(.body.weight(.semibold))
            Text("The playlist starts when the list starts, pauses with it and stops at the end.")
                .font(.subheadline).foregroundStyle(Look.soft)
            ScrollView {
                VStack(spacing: 0) {
                    row("None", value: "")
                    ForEach(names, id: \.self) { n in Divider(); row(n, value: n) }
                }.beastCard(pad: 8)
                if found == nil {
                    ProgressView().frame(maxWidth: .infinity).padding(8)
                } else if let problem {
                    Text(problem).font(.subheadline.weight(.semibold)).foregroundStyle(Look.text)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 4).accessibilityIdentifier("playlistProblem")
                }
            }
        }
        .padding(12)
        .background(Look.page.ignoresSafeArea())
        #if os(macOS)
        .frame(width: 420, height: 460)
        #else
        .presentationDetents([.medium, .large])
        #endif
        .onAppear { chosen = playlist }
        .task { found = await MusicBox.lookup() }
    }

    private func row(_ title: String, value: String) -> some View {
        Button { chosen = value } label: {
            HStack(spacing: 8) {
                Text(title).font(.body.weight(value.isEmpty ? .bold : .semibold)).foregroundStyle(Look.text).lineLimit(1)
                Spacer()
                if chosen == value {
                    Image(systemName: "checkmark").font(.system(size: 20, weight: .black)).foregroundStyle(Paint.of(5).fill)
                }
            }.padding(.vertical, 6).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen == value ? .isSelected : [])
        .accessibilityIdentifier(value.isEmpty ? "playlist-none" : "playlist-\(value)")
    }
}
