#if DEBUG
import Foundation
import BeastCore

/// The store drill: the REAL saving code run against real files in a throwaway folder — two "devices" on one
/// shared file, a file that cannot be read, a damaged file, a restore, removed lists, the change log.
/// Start a debug build with `-storeDrill:/path/to/result.txt`: it writes one PASS/FAIL line per check and quits
/// (exit code = the number of failures) before any window opens. Invented data only; nothing of the app's real
/// folders, iCloud or settings is touched. (iCloud's own behaviour — downloads, eviction — cannot be drilled here.)
@MainActor
enum StoreDrill {
    static func runIfAsked() {
        guard let out = RunMode.value("storeDrill") else { return }
        var lines: [String] = []
        var fails = 0
        func check(_ name: String, _ ok: Bool, _ detail: String = "") {
            lines.append((ok ? "PASS  " : "FAIL  ") + name + (detail.isEmpty ? "" : "  — " + detail))
            if !ok { fails += 1 }
        }
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent("AMSBeastMode-drill-\(UUID().uuidString)")
        func dir(_ name: String) -> URL { let u = base.appendingPathComponent(name); try? fm.createDirectory(at: u, withIntermediateDirectories: true); return u }
        var suites: [String] = []
        func device(_ shared: URL, _ name: String, local: URL? = nil) -> Store {
            let suite = "AMSBeastMode-Drill-\(name)-\(UUID().uuidString)"
            suites.append(suite)
            return Store(root: shared, local: local ?? dir("local-" + name + "-" + String(UUID().uuidString.prefix(4))), drillDefaults: UserDefaults(suiteName: suite))
        }
        func file(_ shared: URL) -> URL { shared.appendingPathComponent(Store.fileName) }
        func onDisk(_ shared: URL) -> AppData? { (try? Data(contentsOf: file(shared))).flatMap { try? JSONDecoder.app.decode(AppData.self, from: $0) } }
        func bytes(_ shared: URL) -> Data? { try? Data(contentsOf: file(shared)) }
        func lock(_ url: URL, _ on: Bool) { try? fm.setAttributes([.posixPermissions: on ? 0o000 : 0o644], ofItemAtPath: url.path) }
        func later() { usleep(30_000) }            // change stamps are whole milliseconds: let one pass so "newer" is really newer
        func id(_ n: Int) -> UUID { UUID(uuidString: String(format: "D0000000-0000-4000-8000-%012d", n))! }
        func list(_ n: Int, _ name: String) -> BeastList {
            BeastList(id: id(n), name: name, paint: n % 7, tasks: [BeastTask(id: id(1000 + n), name: "Sort", minutes: 10)], startMinute: 420, weekdays: [1, 5])
        }
        func names(_ d: AppData?) -> [String] { (d?.liveLists ?? []).map(\.name) }
        func ids(_ d: AppData?) -> Set<UUID> { Set((d?.liveLists ?? []).map(\.id)) }

        // 1. Two devices, one file: nothing either of them saved is lost.
        let R = dir("shared-1")
        let a = device(R, "A"), b = device(R, "B")
        var calls = 0
        a.didChange = { calls += 1 }
        a.save(list(1, "Morning attack")); a.saveNow()
        b.load()
        check("1a a second device reads what the first saved", ids(b.data) == [id(1)] && b.lists.first?.tasks.count == 1)
        b.save(list(2, "Desk clear-out")); b.saveNow()
        a.save(list(3, "Inbox zero")); a.saveNow()                          // A has not loaded B's save
        check("1b both devices' lists are in the file", ids(onDisk(R)) == [id(1), id(2), id(3)])
        check("1c the saving device now holds the other's list too", ids(a.data).contains(id(2)))
        check("1d a new list goes last", a.lists.first?.id == id(1) && Set(a.lists.map(\.order)).count >= 2, "\(a.lists.map(\.order))")

        // 1e. The same list changed on both: the newer change wins, the rest is untouched.
        b.load()
        var onA = a.data.list(id(1))!; onA.name = "changed on A"
        a.save(onA); a.saveNow()
        later()
        var onB = b.data.list(id(1))!; onB.name = "changed on B, later"
        b.save(onB); b.saveNow()
        a.load()
        check("1e the same list changed on both: the newer change wins", onDisk(R)?.list(id(1))?.name == "changed on B, later" && a.data.list(id(1))?.name == "changed on B, later")
        check("1f the other lists are untouched by it", onDisk(R)?.list(id(2))?.name == "Desk clear-out" && onDisk(R)?.list(id(3))?.name == "Inbox zero")

        // 1g. A new order made on one device reaches the other; a finished Beast Mode is kept.
        later()
        a.reorder([id(3), id(1), id(2)]); a.saveNow(); b.load()
        check("1g the new order is the same on both devices", a.lists.map(\.id) == [id(3), id(1), id(2)] && b.lists.map(\.id) == [id(3), id(1), id(2)])
        let run = RunRecord(id: id(50), listID: id(1), listName: "Morning attack", paint: 1, startedAt: Date().addingTimeInterval(-900).toMillisecond, endedAt: .stamp,
                            results: [TaskResult(name: "Sort", plannedSeconds: 600, actualSeconds: 580, outcome: .done), TaskResult(name: "File", plannedSeconds: 300, actualSeconds: 20, outcome: .skipped)])
        a.add(run); a.saveNow(); b.load()
        check("1h a finished Beast Mode reaches the other device whole", b.runs.count == 1 && b.runs.first?.results == run.results && b.runs.first?.startedAt == run.startedAt)

        // 2. A file that exists but cannot be read is never written over.
        let before2 = bytes(R)
        lock(file(R), true)
        a.save(list(4, "Garage raid")); a.saveNow()
        lock(file(R), false)
        check("2a an unreadable file is left exactly as it was", bytes(R) == before2 && before2 != nil)
        check("2b the change waits on the device", a.waitingToShare && a.data.list(id(4)) != nil)
        a.load(); a.saveNow()
        check("2c once readable, the change goes in and nothing else is lost", ids(onDisk(R)) == [id(1), id(2), id(3), id(4)] && !a.waitingToShare)

        // 3. A new, empty device: never the first-start state while the file is unreadable, never a write.
        lock(file(R), true)
        let c = device(R, "C")
        check("3a a new device waits instead of starting from nothing", c.fileState == .waiting && c.lists.isEmpty)
        let before3 = { lock(file(R), false); let x = bytes(R); lock(file(R), true); return x }()
        c.saveNow()
        lock(file(R), false)
        check("3b the waiting device wrote nothing", bytes(R) == before3)
        c.load()
        check("3c once readable it shows everything", c.fileState == .ready && c.lists.count == 4 && c.runs.count == 1)
        let R2 = dir("shared-2")
        let d0 = device(R2, "D"); d0.saveNow()
        check("3d a store that holds nothing never creates a file", !fm.fileExists(atPath: file(R2).path))

        // 4. A damaged shared file: parked, never written over by itself; the person can choose to go on.
        let R3 = dir("shared-3")
        let e0 = device(R3, "E")
        e0.save(list(11, "Shed sweep")); e0.saveNow()
        try? Data("{ this is not a readable file".utf8).write(to: file(R3))
        let garbage = bytes(R3)
        let e = device(R3, "E2", local: e0.localCopyFolder)
        check("4a a damaged file is noticed, and the device still shows its own copy", e.fileState == .damaged && ids(e.data) == [id(11)])
        e.save(list(12, "Attic sort")); e.saveNow()
        check("4b the damaged file is not written over by itself", bytes(R3) == garbage)
        let parked = ((try? fm.contentsOfDirectory(atPath: e.copiesURL.path)) ?? []).filter { $0.hasPrefix("Could not be read") }
        check("4c its bytes are parked once", parked.count == 1, "\(parked.count) parked")
        e.keepThisDevice()
        check("4d after the person's choice the file holds this device's lists", ids(onDisk(R3)) == [id(11), id(12)])

        // 5. An entry the app cannot read stays in the file through loads and saves; the proof of a copy works.
        let R4 = dir("shared-4")
        try? Data(#"{"format":1,"lists":[{"id":"D0000000-0000-4000-8000-000000000021","name":"Fine"},{"id":"D0000000-0000-4000-8000-000000000022","name":"KeepMe","paint":"blue"}]}"#.utf8).write(to: file(R4))
        let f = device(R4, "F")
        f.save(list(23, "New here")); f.saveNow(); f.load(); f.saveNow()
        let text5 = String(data: bytes(R4) ?? Data(), encoding: .utf8) ?? ""
        check("5a an unreadable record survives, written back unchanged", text5.contains("KeepMe") && text5.contains("\"blue\"") && f.data.unreadableCount == 1 && ids(f.data) == [id(21), id(23)], "unreadable: \(f.data.unreadableCount)")
        check("5b a safety copy is proved by reading it back (proveRestore)", f.proveRestore() && f.data.settings.lastRestoreProofAt != nil)

        // 6. A removed list stays removed after the other device saves; saving it again (Undo) puts it back.
        b.load(); a.load()
        let two = a.data.list(id(2))!
        a.remove(two); a.saveNow()
        later()
        b.save(list(5, "Balcony blitz")); b.saveNow()                         // B still held list 2 as live
        a.load()
        check("6a a removed list stays removed after the other device saves", onDisk(R)?.list(id(2)) == nil && onDisk(R)?.lists.first { $0.id == id(2) }?.isRemoved == true && b.data.list(id(2)) == nil && a.data.list(id(2)) == nil)
        check("6b the other device's new list is kept", onDisk(R)?.list(id(5)) != nil)
        later()
        let three = a.data.list(id(3))!
        a.remove(three)
        later()
        a.save(three)                                                        // what an Undo button does
        a.saveNow(); b.load()
        check("6c Undo puts the list back, on both devices, in its old place", a.data.list(id(3))?.name == "Inbox zero" && b.data.list(id(3)) != nil && onDisk(R)?.list(id(3))?.order == three.order)
        a.remove(run); a.saveNow(); b.load()
        check("6d a removed Beast Mode is gone on both, its tombstone kept", a.runs.isEmpty && b.runs.isEmpty && onDisk(R)?.runs.count == 1)

        // 7. A safety copy can be written, read back and restored without losing anything newer.
        b.load()
        check("7pre a safety copy can be made", a.writeCopy(named: "Drill"))
        let copy = a.safetyCopies.first { $0.lastPathComponent.hasPrefix("Drill") }
        later()
        var wrong = a.data.list(id(1))!; wrong.name = "WRONG"
        a.save(wrong); a.save(list(9, "Added by mistake")); a.saveNow()
        b.load()                                                           // B now holds the mistakes too
        later()
        let restored = copy.map { a.restore(from: $0) } ?? false
        later()
        b.save(list(6, "Car clean")); b.saveNow()                           // B saves a minute later, with its old memory
        a.load()
        check("7a the restore is not undone by the other device", restored && onDisk(R)?.list(id(1))?.name == "changed on B, later" && a.data.list(id(1))?.name == "changed on B, later")
        check("7b what was added after the copy is removed with a tombstone, on both", onDisk(R)?.lists.first { $0.id == id(9) }?.isRemoved == true && b.data.list(id(9)) == nil)
        check("7c the other device's own new list is kept", onDisk(R)?.list(id(6)) != nil)
        check("7d a copy of 'now' was kept before putting back", a.safetyCopies.contains { $0.lastPathComponent.hasPrefix("Before putting back") })
        check("7e the day's safety copy was made by itself and can be read", a.safetyCopies.contains { $0.lastPathComponent.hasPrefix("Daily ") && a.peek($0) != nil })

        // 8. This device's own copy outside iCloud: written at every save, read first at the next start.
        let R6 = dir("shared-6")
        let h0 = device(R6, "H")
        h0.save(list(31, "Only here so far")); h0.saveNow()
        try? fm.removeItem(at: file(R6))                                      // the shared file is gone (iCloud off, say)
        let h = device(dir("shared-6b"), "H2", local: h0.localCopyFolder)
        check("8a what this device knew is there at the next start, without the shared file", ids(h.data) == [id(31)])
        h.saveNow()
        check("8b and it goes into the shared file it now finds itself with", ids(onDisk(dir("shared-6b"))) == [id(31)])

        // 9. Old removed records lose their content once — and that does not start a round of saves.
        let R5 = dir("shared-5")
        var old = list(41, "Old words")
        old.removedAt = Date().addingTimeInterval(-40 * 86_400).toMillisecond; old.changedAt = old.removedAt!
        var seed = AppData(lists: [BeastList(id: id(40), name: "Stays", changedAt: .stamp), old])
        seed.savedAt = .stamp
        try? JSONEncoder.app.encode(seed).write(to: file(R5))
        let g = device(R5, "G"); g.saveNow()
        let first9 = onDisk(R5)?.lists
        g.load(); g.saveNow(); g.load(); g.saveNow()
        let gone9 = first9?.first { $0.id == id(41) }
        check("9a a list removed 40 days ago has no content left", gone9?.name == "" && gone9?.tasks.isEmpty == true && gone9?.isRemoved == true)
        check("9b and later loads and saves change nothing more", onDisk(R5)?.lists == first9)

        // 10. The change log gets a line per change and is only ever added to.
        func logLines(_ s: Store) -> Int { s.readLog(limit: .max).count }
        let n0 = logLines(a)
        a.save(list(60, "Log list"))
        var ch = a.data.list(id(60))!; ch.name = "changed"; a.save(ch)
        a.remove(ch)
        check("10a a new, a changed and a removed list give a line each", logLines(a) == n0 + 3, "\(n0) → \(logLines(a))")
        let logFile = ((try? fm.contentsOfDirectory(at: a.logURL, includingPropertiesForKeys: nil)) ?? []).first { $0.lastPathComponent.contains(a.defaults.string(forKey: "deviceID") ?? "?") }
        if let logFile {
            let n1 = logLines(a)
            lock(logFile, true)
            a.save(list(61, "Held list"))                             // cannot be written now: must wait, never replace
            lock(logFile, false)
            a.save(list(62, "Free list"))
            check("10b no log line is lost and none replaced", logLines(a) == n1 + 2, "\(n1) → \(logLines(a))")
        } else { check("10b this device has its own log file", false) }

        // 12. iCloud never says "the newest version is here": the device waits, says why, and after its limit
        //     reads the file anyway — merged, and its own change goes into the file too.
        let R7 = dir("shared-7")
        let w0 = device(R7, "W0")
        w0.save(list(71, "From the other device")); w0.saveNow()
        let before12 = bytes(R7)
        Store.drillBornNeverCurrent = true
        let w = device(R7, "W")
        check("12a it waits and says why", w.fileState == .waiting && !w.waitReason.isEmpty && w.storageNotice?.contains("Why:") == true, w.waitReason)
        w.save(list(72, "Typed while waiting")); w.saveNow()
        check("12b while waiting nothing is written to the shared file", bytes(R7) == before12 && ids(w.data) == [id(72)])
        w.waitTick(blocking: true)
        check("12c after the limit it is read anyway and merged", w.fileState == .ready && ids(w.data) == [id(71), id(72)], names(w.data).joined(separator: ", "))
        w.saveNow()
        check("12d then both are in the shared file", ids(onDisk(R7)) == [id(71), id(72)])
        try? Data("not json".utf8).write(to: file(dir("shared-7b")))
        let w2 = device(dir("shared-7b"), "W2")
        Store.drillBornNeverCurrent = false
        w2.save(list(73, "Mine")); w2.waitTick(blocking: true)
        check("12e a damaged file read anyway is never written over", w2.fileState == .damaged && bytes(dir("shared-7b")) == Data("not json".utf8))

        // 11. The app is told when the lists changed (it plans its reminders from that) — once the main queue has had its turn.
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        check("11 didChange was called after the lists changed", calls >= 1, "\(calls) calls")

        lines.append(fails == 0 ? "ALL \(lines.count) CHECKS PASSED" : "\(fails) CHECKS FAILED")
        try? lines.joined(separator: "\n").appending("\n").write(to: URL(fileURLWithPath: out), atomically: true, encoding: .utf8)
        try? fm.removeItem(at: base)
        for s in suites { UserDefaults.standard.removePersistentDomain(forName: s) }
        exit(Int32(min(fails, 100)))
    }
}
#endif
