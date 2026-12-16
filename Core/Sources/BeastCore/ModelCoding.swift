import Foundation

// How lists, tasks and finished Beast Modes are read from and written to the file — as extensions, so the plain
// inits in Model.swift stay. The rule (see Decoding.swift): a MISSING field gets its default; a field that is there
// with the wrong kind of value makes the whole record unreadable, and it is then kept in the file as raw JSON
// (`AppData.unreadable`) — never emptied, never saved back as defaults.
// 🚨 A new stored field in Model.swift: add it to BOTH init(from:) and encode(to:) here, and raise AppData.currentFormat.

extension BeastTask: Codable {
    enum CodingKeys: String, CodingKey { case id, name, minutes }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // No id = not a task we can tell from another: the record it sits in is kept raw.
        self.init(id: try c.decode(UUID.self, forKey: .id), name: try c.get(.name, ""), minutes: try c.get(.minutes, 5))
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id); try c.encode(name, forKey: .name); try c.encode(minutes, forKey: .minutes)
    }
}

extension BeastList: Record {
    public static var kindName: String { "List" }
    enum CodingKeys: String, CodingKey {
        case id, name, paint, tasks, startMinute, day, weekdays, everyWeeks, weekAnchor, monthDay, monthWeek, monthWeekday, inCalendar, calendarEventID, reminders, order, changedAt, removedAt, sound, hard, playlist, playlistName, archivedAt
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // 0.8: only a Spotify playlist counts. A 0.7 Apple Music playlist name is read as "no music".
        let music = SpotifyLink.isPlaylistURI(try c.get(.playlist, "")) ? try c.get(.playlist, "") : ""
        self.init(id: try c.decode(UUID.self, forKey: .id),
                  name: try c.get(.name, ""), paint: try c.get(.paint, 0), tasks: try c.get(.tasks, []),
                  startMinute: try c.opt(.startMinute), day: try c.opt(.day), weekdays: try c.get(.weekdays, []),
                  everyWeeks: try c.get(.everyWeeks, 1), weekAnchor: try c.opt(.weekAnchor),
                  monthDay: try c.opt(.monthDay), monthWeek: try c.opt(.monthWeek), monthWeekday: try c.opt(.monthWeekday),
                  inCalendar: try c.get(.inCalendar, false), calendarEventID: try c.opt(.calendarEventID),
                  reminders: try c.get(.reminders, true), order: try c.get(.order, 0),
                  // No stamp in the file: older than anything, so it never wins a merge by accident.
                  changedAt: try c.get(.changedAt, .distantPast), removedAt: try c.opt(.removedAt),
                  sound: try c.get(.sound, ""), hard: try c.get(.hard, false), playlist: music,
                  playlistName: music.isEmpty ? "" : try c.get(.playlistName, ""), archivedAt: try c.opt(.archivedAt))
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id); try c.encode(name, forKey: .name); try c.encode(paint, forKey: .paint)
        try c.encode(sound, forKey: .sound); try c.encode(hard, forKey: .hard); try c.encode(playlist, forKey: .playlist)
        try c.encode(playlistName, forKey: .playlistName); try c.encodeIfPresent(archivedAt, forKey: .archivedAt)
        try c.encode(tasks, forKey: .tasks); try c.encodeIfPresent(startMinute, forKey: .startMinute)
        try c.encodeIfPresent(day, forKey: .day); try c.encode(weekdays, forKey: .weekdays)
        try c.encode(everyWeeks, forKey: .everyWeeks); try c.encodeIfPresent(weekAnchor, forKey: .weekAnchor)
        try c.encodeIfPresent(monthDay, forKey: .monthDay); try c.encodeIfPresent(monthWeek, forKey: .monthWeek)
        try c.encodeIfPresent(monthWeekday, forKey: .monthWeekday)
        try c.encode(inCalendar, forKey: .inCalendar); try c.encodeIfPresent(calendarEventID, forKey: .calendarEventID)
        try c.encode(reminders, forKey: .reminders); try c.encode(order, forKey: .order)
        try c.encode(changedAt, forKey: .changedAt); try c.encodeIfPresent(removedAt, forKey: .removedAt)
    }
    /// Only the id and the bookkeeping. (The calendar's name for its event stays: a device that still has to take
    /// the event out of Apple Calendar finds it by that.)
    public var blanked: BeastList {
        BeastList(id: id, calendarEventID: calendarEventID, reminders: false, order: order, changedAt: changedAt, removedAt: removedAt)
    }
}

extension RunRecord: Record {
    public static var kindName: String { "Beast Mode" }
    enum CodingKeys: String, CodingKey { case id, listID, listName, paint, startedAt, endedAt, results, changedAt, removedAt, photo, hard }
    private static let noList = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(UUID.self, forKey: .id),
                  listID: try c.get(.listID, RunRecord.noList), listName: try c.get(.listName, ""), paint: try c.get(.paint, 0),
                  startedAt: try c.get(.startedAt, .distantPast), endedAt: try c.get(.endedAt, .distantPast),
                  results: try c.get(.results, []),
                  changedAt: try c.get(.changedAt, .distantPast), removedAt: try c.opt(.removedAt),
                  photo: try c.opt(.photo), hard: try c.get(.hard, false))
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id); try c.encode(listID, forKey: .listID); try c.encode(listName, forKey: .listName)
        try c.encode(paint, forKey: .paint); try c.encode(startedAt, forKey: .startedAt); try c.encode(endedAt, forKey: .endedAt)
        try c.encode(results, forKey: .results)
        try c.encodeIfPresent(photo, forKey: .photo); try c.encode(hard, forKey: .hard)
        try c.encode(changedAt, forKey: .changedAt); try c.encodeIfPresent(removedAt, forKey: .removedAt)
    }
    public var blanked: RunRecord {
        RunRecord(id: id, listID: listID, listName: "", paint: 0, startedAt: startedAt, endedAt: endedAt, results: [], changedAt: changedAt, removedAt: removedAt, photo: photo)
    }
}
