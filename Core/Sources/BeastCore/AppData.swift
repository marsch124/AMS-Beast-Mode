import Foundation

/// Everything in the file. The lists of records are named in ONE place (`visit`); merging, counting, safety copies
/// and the tombstone rules all walk that one list, so a new kind of record cannot be forgotten in one of them.
public struct AppData: Equatable, Sendable {
    /// 🚨 Raise by one whenever a stored field is added anywhere in Model.swift (and add it in ModelCoding.swift).
    public static let currentFormat = 4   // 2: monthly repeats (0.2); 3: sound, hard mode, playlist, proof photo (0.7); 4: Spotify playlist + its name, archived (0.8)
    public var format = AppData.currentFormat
    public var savedAt = Date.distantPast
    public var settings = AppSettings()

    /// Every list, the removed ones too (they stay as tombstones). Screens use `liveLists`.
    public var lists: [BeastList] = []
    /// Every finished Beast Mode, the removed ones too. Screens use `liveRuns`.
    public var runs: [RunRecord] = []

    /// Entries this version could not read, per list name, kept exactly as they were in the file.
    public var unreadable: [String: [JSONValue]] = [:]

    public init() {}
    public init(lists: [BeastList], runs: [RunRecord] = []) { self.lists = lists; self.runs = runs }

    /// The one list of lists. A new kind of record is added here and nowhere else.
    public static func visit<V: CollectionVisitor>(_ v: inout V) {
        v.visit("lists", \.lists); v.visit("runs", \.runs)
    }
}

public protocol CollectionVisitor {
    mutating func visit<T: Record>(_ name: String, _ path: WritableKeyPath<AppData, [T]>)
}

/// The few settings every device shares. Device-only choices live in UserDefaults, never here.
public struct AppSettings: Codable, Equatable, Sendable {
    public var modifiedAt: Date = .distantPast
    /// When a safety copy was last proved (written, read back, counted).
    public var lastRestoreProofAt: Date? = nil
    /// 0.7: the owner's own shouts. nil = the seven the app came with; an empty list = no shout, only the task's name.
    public var shouts: [String]? = nil
    public init() {}
    enum CodingKeys: String, CodingKey { case modifiedAt, lastRestoreProofAt, shouts }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        modifiedAt = try c.get(.modifiedAt, .distantPast)
        lastRestoreProofAt = try c.opt(.lastRestoreProofAt)
        shouts = try c.opt(.shouts)
    }
}

// MARK: - Reading and writing the file

extension AppData: Codable {
    private struct Reader: CollectionVisitor {
        let c: KeyedDecodingContainer<AnyKey>
        var data: AppData
        var failure: Error?
        mutating func visit<T: Record>(_ name: String, _ path: WritableKeyPath<AppData, [T]>) {
            do {
                let r: (items: [T], unreadable: [JSONValue]) = try c.lossy(AnyKey(name))
                data[keyPath: path] = r.items
                if !r.unreadable.isEmpty { data.unreadable[name] = r.unreadable }
            } catch { failure = failure ?? error }
        }
    }
    private struct Writer: CollectionVisitor {
        var c: KeyedEncodingContainer<AnyKey>
        let data: AppData
        var failure: Error?
        mutating func visit<T: Record>(_ name: String, _ path: WritableKeyPath<AppData, [T]>) {
            do {
                var list = c.nestedUnkeyedContainer(forKey: AnyKey(name))
                for r in data[keyPath: path] { try list.encode(r) }
                // What could not be read goes back into the file exactly as it was.
                for raw in data.unreadable[name] ?? [] { try list.encode(raw) }
            } catch { failure = failure ?? error }
        }
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        var r = Reader(c: c, data: AppData())
        r.data.format = try c.get(AnyKey("format"), 1)
        r.data.savedAt = try c.get(AnyKey("savedAt"), .distantPast)
        r.data.settings = try c.get(AnyKey("settings"), AppSettings())
        AppData.visit(&r)
        if let f = r.failure { throw f }
        self = r.data
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        try c.encode(format, forKey: AnyKey("format"))
        try c.encode(savedAt, forKey: AnyKey("savedAt"))
        try c.encode(settings, forKey: AnyKey("settings"))
        var w = Writer(c: c, data: self)
        AppData.visit(&w)
        if let f = w.failure { throw f }
    }
}

// MARK: - Two copies become one

extension AppData {
    private struct Merger: CollectionVisitor {
        let a: AppData, b: AppData
        var out: AppData
        mutating func visit<T: Record>(_ name: String, _ path: WritableKeyPath<AppData, [T]>) {
            out[keyPath: path] = mergeRecords(a[keyPath: path], b[keyPath: path])
            let raws = (a.unreadable[name] ?? []) + (b.unreadable[name] ?? []).filter { !(a.unreadable[name] ?? []).contains($0) }
            out.unreadable[name] = raws.isEmpty ? nil : raws
        }
    }

    /// Newest change per record wins (by `changedAt`; a removal is a change); nothing either side holds is dropped.
    /// The same on every device.
    public static func merged(_ a: AppData, _ b: AppData) -> AppData {
        var m = Merger(a: a, b: b, out: a)
        visit(&m)
        var out = m.out
        out.format = max(a.format, b.format)
        out.savedAt = max(a.savedAt, b.savedAt)
        out.settings = b.settings.modifiedAt > a.settings.modifiedAt ? b.settings : a.settings
        return out
    }

    private struct Counter: CollectionVisitor {
        let data: AppData
        var live: [String: Int] = [:]
        var all = 0
        mutating func visit<T: Record>(_ name: String, _ path: WritableKeyPath<AppData, [T]>) {
            live[name] = data[keyPath: path].filter { !$0.isRemoved }.count
            all += data[keyPath: path].count
        }
    }
    /// How many live records of every kind — what a safety copy must match when it is read back.
    public var counts: [String: Int] { var c = Counter(data: self); AppData.visit(&c); return c.live }
    /// Not a single record, live or removed, and nothing unreadable: a file like this is never written.
    public var holdsNothing: Bool { var c = Counter(data: self); AppData.visit(&c); return c.all == 0 && unreadable.isEmpty }
    public var isEmpty: Bool { counts.values.allSatisfy { $0 == 0 } }
    public var unreadableCount: Int { unreadable.values.reduce(0) { $0 + $1.count } }

    // MARK: What the screens show (live records only)

    /// The lists that are neither removed nor archived, in the owner's order (then by name): the front page,
    /// the reminders, Siri, and the count of seven all use these.
    public var liveLists: [BeastList] {
        lists.filter { !$0.isRemoved && !$0.isArchived }.sorted { ($0.order, $0.name, $0.id.uuidString) < ($1.order, $1.name, $1.id.uuidString) }
    }
    /// 0.8: the archived lists (not removed), newest archived first.
    public var archivedLists: [BeastList] {
        lists.filter { !$0.isRemoved && $0.isArchived }
            .sorted { ($0.archivedAt ?? .distantPast, $0.id.uuidString) > ($1.archivedAt ?? .distantPast, $1.id.uuidString) }
    }
    /// Seven lists are on the front page: no new list, no duplicate, and no archived list can be brought back.
    public var isFull: Bool { liveLists.count >= Limits.maxLists }
    /// The finished Beast Modes that are not removed, newest first.
    public var liveRuns: [RunRecord] {
        runs.filter { !$0.isRemoved }.sorted { ($0.startedAt, $0.id.uuidString) > ($1.startedAt, $1.id.uuidString) }
    }
    public func list(_ id: UUID) -> BeastList? { lists.first { $0.id == id && !$0.isRemoved } }
    public func run(_ id: UUID) -> RunRecord? { runs.first { $0.id == id && !$0.isRemoved } }
}
