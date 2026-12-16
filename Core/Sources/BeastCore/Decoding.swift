import Foundation

// Copied from AMS Dive Log's hardened store (itself AMS Health Mgt's, safety review of 30 Nov 2026) — keep in step.
// Every record decodes TOLERANTLY towards what is MISSING: a missing key gets its default and an unknown key is
// ignored — so a newer version never fails to read an older file, and an older device never fails to read a newer one.
// But a key that is THERE with the wrong kind of value makes the record unreadable, and an unreadable record is kept
// exactly as it is in the file (see `lossy`), never replaced by defaults: defaults would be saved back and the real
// content lost.

public extension KeyedDecodingContainer {
    /// The value, or the fallback when the key is missing or null. Throws when the value is of the wrong kind.
    func get<T: Decodable>(_ key: Key, _ fallback: T) throws -> T { try decodeIfPresent(T.self, forKey: key) ?? fallback }
    func opt<T: Decodable>(_ key: Key) throws -> T? { try decodeIfPresent(T.self, forKey: key) }

    /// A list read element by element. What cannot be read is handed back untouched, to be written back as it was.
    /// Throws only when an entry cannot even be KEPT as it is (a number no computer number can hold): then the whole
    /// file counts as damaged and a person decides — the rest of the list is never silently dropped.
    func lossy<T: Decodable>(_ key: Key) throws -> (items: [T], unreadable: [JSONValue]) {
        guard contains(key) else { return ([], []) }
        guard var list = try? nestedUnkeyedContainer(forKey: key) else {
            // The key holds something that is not a list: keep it whole.
            if let raw = try? decode(JSONValue.self, forKey: key), raw != .null { return ([], [raw]) }
            return ([], [])
        }
        var items: [T] = [], bad: [JSONValue] = []
        while !list.isAtEnd {
            // The quick way first: read the record straight from the file (a failed read does not move on in the list).
            // Only what cannot be read is taken a second time, as raw JSON, to be kept exactly as it is.
            if let item = try? list.decode(T.self) { items.append(item); continue }
            let raw = try list.decode(JSONValue.self)
            if raw != .null { bad.append(raw) }
        }
        return (items, bad)
    }
}

/// Any JSON value, kept exactly — for records this version cannot read.
public enum JSONValue: Codable, Equatable, Sendable {
    case null, bool(Bool), number(Double), string(String), array([JSONValue]), object([String: JSONValue])
    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let v = try? c.decode(Bool.self) { self = .bool(v) }
        else if let v = try? c.decode(Double.self) { self = .number(v) }
        else if let v = try? c.decode(String.self) { self = .string(v) }
        else if let v = try? c.decode([JSONValue].self) { self = .array(v) }
        else { self = .object(try c.decode([String: JSONValue].self)) }
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let v): try c.encode(v)
        case .number(let v): if v == v.rounded(), abs(v) < 9_007_199_254_740_992 { try c.encode(Int64(v)) } else { try c.encode(v) }
        case .string(let v): try c.encode(v)
        case .array(let v): try c.encode(v)
        case .object(let v): try c.encode(v)
        }
    }
}

public extension Date {
    /// A moment cut to whole milliseconds — what the file holds. Stamps are made with this, so a record read back
    /// from the file is exactly equal to the one in memory.
    var toMillisecond: Date { Date(timeIntervalSinceReferenceDate: (timeIntervalSinceReferenceDate * 1000).rounded() / 1000) }
    static var stamp: Date { Date().toMillisecond }
}

/// A record that can be merged between devices: the newest change wins, removed ones carry a tombstone.
/// (BeastList and RunRecord; their bookkeeping is `changedAt` and `removedAt`.)
public protocol Record: Codable, Identifiable, Equatable where ID == UUID {
    var id: UUID { get }
    var changedAt: Date { get set }
    /// Set when the record was removed; the record stays so other devices learn of it.
    var removedAt: Date? { get set }
    var isRemoved: Bool { get }
    /// The plain word for this kind of record, for the change log ("List", "Beast Mode").
    static var kindName: String { get }
    /// The same record with only its id and its bookkeeping left.
    var blanked: Self { get }
}

/// Newest change per record wins; records only one side knows are kept. Order: a's order, then b's new ones.
/// Two different versions with the very same time are settled the same way on every device (never by which side
/// was given first), so two devices cannot each keep their own: the removed one wins, else the one whose text sorts last.
public func mergeRecords<T: Record>(_ a: [T], _ b: [T]) -> [T] {
    var byID: [UUID: T] = [:]
    var order: [UUID] = []
    for r in a { if byID[r.id] == nil { order.append(r.id) }; byID[r.id] = r }
    for r in b {
        if let have = byID[r.id] {
            if r.changedAt > have.changedAt { byID[r.id] = r }
            else if r.changedAt == have.changedAt, r != have, tieWins(r, over: have) { byID[r.id] = r }
        } else { byID[r.id] = r; order.append(r.id) }
    }
    return order.compactMap { byID[$0] }
}
private func tieWins<T: Record>(_ r: T, over have: T) -> Bool {
    if r.isRemoved != have.isRemoved { return r.isRemoved }
    return tieKey(r) > tieKey(have)
}
private func tieKey<T: Record>(_ r: T) -> String {
    ((try? JSONEncoder.line.encode(r)).flatMap { String(data: $0, encoding: .utf8) }) ?? r.id.uuidString
}

public func newID(_ prefix: String) -> String { prefix + "_" + UUID().uuidString.prefix(12).lowercased() }

public extension JSONDecoder {
    /// Reads moments with or without parts of a second.
    static let app: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { dec in
            let text = try dec.singleValueContainer().decode(String.self)
            if let v = try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) { return v.toMillisecond }
            if let v = try? Date(text, strategy: Date.ISO8601FormatStyle()) { return v }
            throw DecodingError.dataCorrupted(.init(codingPath: dec.codingPath, debugDescription: "not a moment: \(text)"))
        }
        return d
    }()
}
public extension JSONEncoder {
    private static func moments(_ e: JSONEncoder) {
        e.dateEncodingStrategy = .custom { date, enc in
            var c = enc.singleValueContainer()
            try c.encode(Moment.text(date))
        }
    }
    static let app: JSONEncoder = { let e = JSONEncoder(); moments(e); e.outputFormatting = [.sortedKeys, .prettyPrinted]; return e }()
    /// One line, for the change log and for settling ties.
    static let line: JSONEncoder = { let e = JSONEncoder(); moments(e); e.outputFormatting = [.sortedKeys]; return e }()
}

/// A moment as the file holds it: "2026-11-30T10:00:00.163Z", from WHOLE milliseconds counted by ourselves.
public enum Moment {
    public static func text(_ date: Date) -> String {
        let ms = (date.timeIntervalSince1970 * 1000).rounded()
        let whole = (ms / 1000).rounded(.down)
        let part = Int(ms - whole * 1000)
        let base = Date(timeIntervalSince1970: whole).formatted(Date.ISO8601FormatStyle())      // "…T10:00:00Z"
        return base.dropLast() + "." + String(format: "%03d", part) + "Z"
    }
    /// The day of a moment on the device's own clock, "2026-12-16" — for the names of safety copies and log files.
    public static func localDay(_ date: Date = Date()) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = .current
        f.calendar = Calendar(identifier: .gregorian)
        return f.string(from: date)
    }
}

/// A coding key made from any text — the collections of the file are named in ONE place (`AppData.visit`).
public struct AnyKey: CodingKey {
    public var stringValue: String
    public var intValue: Int? { nil }
    public init(_ s: String) { stringValue = s }
    public init?(stringValue: String) { self.stringValue = stringValue }
    public init?(intValue: Int) { return nil }
}
