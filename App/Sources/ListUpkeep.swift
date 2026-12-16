import Foundation
import BeastCore

/// 0.8: small things put right later, when they could not be done at the moment — whenever the app comes to the
/// front and after a list was saved. Never in a test or picture run, never on a device that needs an update.
extension Store {
    private enum Upkeep {
        @MainActor static var tidying = false
        /// When Spotify was last asked for a playlist's name (at most once in 10 minutes each).
        @MainActor static var asked: [String: Date] = [:]
    }

    func upkeep() {
        tidyArchivedCalendar()
        fillPlaylistNames()
    }

    /// An archived list must have no calendar event. One that is still known (the calendar was off or failed when
    /// the list was archived, or the event was made a moment after the archiving) is taken out now — quietly,
    /// and only when Calendar access is already given (this never asks for it).
    func tidyArchivedCalendar() {
        guard !isTestRun, !needsUpdate, !Upkeep.tidying, CalendarSync.hasAccess else { return }
        let left = archived.filter { $0.calendarEventID != nil }
        guard !left.isEmpty else { return }
        Upkeep.tidying = true
        Task { @MainActor in
            defer { Upkeep.tidying = false }
            for list in left {
                let result = await CalendarSync.apply(list)   // archived = "not in the calendar": this removes the event
                // Saved only when the event is really gone and the list still names it: one real change, once.
                guard result.problem == nil, result.eventID == nil,
                      var now = self.data.lists.first(where: { $0.id == list.id && !$0.isRemoved && $0.isArchived }),
                      now.calendarEventID != nil else { continue }
                now.calendarEventID = nil
                self.save(now)
            }
        }
    }

    /// A list with a Spotify playlist but without its name (Done was pressed before Spotify answered, or there was
    /// no internet): ask again. The name is kept ON THIS DEVICE only (`PlaylistNames`) — the list itself is not
    /// saved for it, so a real change made on another device can never lose against it. The next real Save of
    /// the list writes the name into it.
    func fillPlaylistNames() {
        guard !isTestRun, !needsUpdate else { return }
        let now = Date()
        for uri in Set((lists + archived).filter({ !$0.playlist.isEmpty && $0.playlistName.isEmpty }).map(\.playlist))
        where PlaylistNames.name(of: uri) == nil {
            guard now.timeIntervalSince(Upkeep.asked[uri] ?? .distantPast) > 600 else { continue }
            Upkeep.asked[uri] = now
            Task { @MainActor in
                guard let name = await SpotifyName.of(uri) else { return }
                PlaylistNames.keep(name, for: uri)
                self.objectWillChange.send()   // the screens show it
            }
        }
    }
}

/// Playlist names Spotify gave, kept on this device (never in the shared file): playlist → name, the newest 50.
enum PlaylistNames {
    private static let key = "spotifyPlaylistNames"
    static func name(of uri: String) -> String? {
        let n = (UserDefaults.standard.dictionary(forKey: key) as? [String: String])?[uri]
        return n?.isEmpty == false ? n : nil
    }
    static func keep(_ name: String, for uri: String) {
        guard SpotifyLink.isPlaylistURI(uri), !name.isEmpty, !Prefs.quiet else { return }
        var all = (UserDefaults.standard.dictionary(forKey: key) as? [String: String]) ?? [:]
        if all.count >= 50, all[uri] == nil { all.removeAll() }
        all[uri] = name
        UserDefaults.standard.set(all, forKey: key)
    }
}
