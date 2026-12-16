import Foundation

/// 0.9: a real one-off — a list set for ONE day with a start time, Repeat: Never — is done for good once it was run
/// to its end on or after that day, so it moves to Archived by itself. Not when the run was cut short with End,
/// never a repeating list, never a list without a start time (that one is started by hand, again and again), and
/// not after a try-out run BEFORE its day.
public enum ArchiveRule {
    /// `completed` = the last task was ticked Done or Skipped (not ended with End).
    /// `startedOn` = the day the run started, "yyyy-MM-dd" (as `Schedule.dayString` gives it).
    public static func afterRun(_ list: BeastList, completed: Bool, startedOn: String) -> Bool {
        guard completed, !list.repeats, list.startMinute != nil, let day = list.day, !list.isArchived, !list.isRemoved else { return false }
        return startedOn >= day   // "yyyy-MM-dd" sorts as the days do
    }

    /// 0.10: "Run again" is offered for an archived one-off only: one day, a start time, Repeat: Never.
    public static func canRunAgain(_ list: BeastList) -> Bool {
        list.isArchived && !list.isRemoved && !list.repeats && list.startMinute != nil && list.day != nil
    }

    /// The next possible day for a start at `minute` (minutes after midnight): today while that time is still
    /// ahead, else tomorrow. "yyyy-MM-dd".
    public static func nextDay(minute: Int, now: Date, _ c: Calendar) -> String {
        let today = Schedule.dayString(now, c)
        if let at = Schedule.date(day: today, minute: minute, c), at > now { return today }
        return Schedule.dayString(c.date(byAdding: .day, value: 1, to: now) ?? now, c)
    }
}

/// 0.11: "Music off" on the run screen switches this run's Spotify music off until "Music on" (or the end).
public enum MusicOffRule {
    /// May the app touch Spotify's play/pause when the LIST is paused or goes on? Only when this run's music
    /// is the app's (it asked for it or it really started) and it was not switched off for this run.
    public static func followsThePause(musicIsOurs: Bool, musicOff: Bool) -> Bool { musicIsOurs && !musicOff }
    /// The "Music off" button is offered exactly while the song line shows; "Music on" while it is off.
    /// Music on while the list is paused only un-sets the switch: the music starts when the list goes on.
    public static func playsAtOnce(runPaused: Bool) -> Bool { !runPaused }
}

/// 0.9: the "now playing" line of the run screen — when it shows, and what it says.
public enum NowPlayingRule {
    /// "song · artist" (only the song without an artist), or nil = no line. It shows only while THIS run's
    /// Spotify music plays: the run's music really started, the run is not paused, Spotify is not paused, there is
    /// a song — and, where Spotify tells which playlist it plays (`context`; nil = not told), it is the list's own.
    /// 0.11: never while the music was switched off for this run (`musicOff`).
    public static func line(track: String?, artist: String?, musicStarted: Bool, runPaused: Bool, spotifyPaused: Bool,
                            context: String?, playlist: String, musicOff: Bool = false) -> String? {
        let name = ListDraft.tidy(track ?? "")
        guard !musicOff, musicStarted, !runPaused, !spotifyPaused, !name.isEmpty, context == nil || context == playlist else { return nil }
        let by = ListDraft.tidy(artist ?? "")
        return by.isEmpty ? name : "\(name) · \(by)"
    }
}
