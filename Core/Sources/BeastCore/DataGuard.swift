import Foundation

// The pure rules behind "a list must never be lost and a removed one must never come back".
// No disk here — the Store calls these and they are tested.

public enum DataGuard {
    /// How long a removed record keeps its content (for Undo and for "put it back" on another device).
    public static let keepRemovedContentDays = 30

    private struct Blanker: CollectionVisitor {
        var data: AppData
        let now: Date
        var changed = false
        mutating func visit<T: Record>(_ name: String, _ path: WritableKeyPath<AppData, [T]>) {
            let keep = TimeInterval(DataGuard.keepRemovedContentDays) * 86_400
            for i in data[keyPath: path].indices {
                let r = data[keyPath: path][i]
                guard let gone = r.removedAt, now.timeIntervalSince(gone) > keep, r.blanked != r else { continue }
                var e = r.blanked
                e.changedAt = max(r.changedAt, gone.addingTimeInterval(keep)).toMillisecond
                data[keyPath: path][i] = e
                changed = true
            }
        }
    }
    /// Removed records lose their CONTENT 30 days after the removal; the empty tombstone stays for good, so an
    /// old device can never bring the record back. Every device stamps it with the same moment.
    public static func blankOldTombstones(_ data: AppData, now: Date = Date()) -> (data: AppData, changed: Bool) {
        var b = Blanker(data: data, now: now)
        AppData.visit(&b)
        return (b.data, b.changed)
    }

    public struct Restored: Equatable {
        public var data: AppData
        /// Records that exist now but not in the copy — they are removed (with a tombstone), visibly.
        public var removed: Int
        public var broughtBack: Int
    }
    private struct Restorer: CollectionVisitor {
        let copy: AppData, current: AppData, now: Date
        var out: AppData
        var removed = 0, back = 0
        mutating func visit<T: Record>(_ name: String, _ path: WritableKeyPath<AppData, [T]>) {
            var list = copy[keyPath: path]
            let inCopy = Set(list.map(\.id))
            for i in list.indices { list[i].changedAt = now; if !list[i].isRemoved { back += 1 } }
            for var r in current[keyPath: path] where !inCopy.contains(r.id) {
                if !r.isRemoved { removed += 1; r.removedAt = now }
                r.changedAt = now
                list.append(r)
            }
            out[keyPath: path] = list
        }
    }
    /// Everything as it was in a safety copy — in a form that HOLDS on every device: each restored record is
    /// stamped "now", so it wins over the newer versions other devices still have; what exists now but not in
    /// the copy is removed with a tombstone, never silently.
    public static func restored(copy: AppData, current: AppData, now: Date = .stamp) -> Restored {
        var r = Restorer(copy: copy, current: current, now: now, out: copy)
        AppData.visit(&r)
        var out = r.out
        out.settings.modifiedAt = now
        out.unreadable = AppData.merged(current, copy).unreadable
        out.format = max(copy.format, current.format)
        out.savedAt = now
        return Restored(data: out, removed: r.removed, broughtBack: r.back)
    }
}
