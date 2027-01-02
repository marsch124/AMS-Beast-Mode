import Foundation
import SwiftUI
import CryptoKit
import BeastCore

/// Everything the app knows, and the only thing allowed to touch disk.
/// One file in the app's iCloud folder (iPhone and Mac read the same one), merged per record before every
/// write; this device's own full copy outside iCloud; a safety copy each day (60 kept, each read back before it
/// counts); every change written to a log with its before and after.
/// The pattern is AMS Dive Log's hardened store (from AMS Health Mgt, safety review of 30 Nov 2026) — keep them in step:
///   • nothing is ever written over a file that exists but could not be read;
///   • a file that holds nothing is never written;
///   • a record that cannot be read stays in the file as it is.
@MainActor
final class Store: ObservableObject {
    @Published private(set) var data = AppData() {
        didSet { if data.lists != oldValue.lists || data.runs != oldValue.runs { noteChange() } }
    }
    /// The lists that are not removed, in the owner's order.
    var lists: [BeastList] { data.liveLists }
    /// The finished Beast Modes that are not removed, newest first.
    var runs: [RunRecord] { data.liveRuns }

    /// Called on the main actor after the lists or the finished Beast Modes changed for ANY reason — an edit here,
    /// another device's save, a restore — so the app can plan its reminders again. Several changes in one go give one call.
    var didChange: (() -> Void)?
    private var changeNoted = false
    private func noteChange() {
        guard !changeNoted else { return }
        changeNoted = true
        Task { @MainActor [weak self] in
            self?.changeNoted = false
            self?.didChange?()
        }
    }

    @Published var syncPlace = "This device"
    @Published private(set) var lastSynced: Date?
    @Published private(set) var safetyCopies: [URL] = []
    /// Copies iCloud had set aside (two devices wrote at the same moment) that this device merged in.
    @Published private(set) var conflictsMerged = 0
    /// The one short message at the bottom of the screen; gone by itself after four seconds.
    @Published var toast: Toast?
    private var toastWork: Task<Void, Never>?
    /// What iCloud says about the shared file right now.
    @Published private(set) var cloudState = ""
    @Published private(set) var syncing = false
    /// Why the last save did not go through; nil once a save works again.
    @Published private(set) var saveProblem: String?
    /// A newer version of the app saved the shared file. This older one does not write it.
    var needsUpdate: Bool { data.format > AppData.currentFormat }

    let isTestRun: Bool
    /// The app's own folder (in iCloud when iCloud Drive is on).
    let home: URL
    private let dataURL: URL
    /// This device's own full copy, outside iCloud. Read first at every start and written at every save.
    private let localURL: URL
    let copiesURL: URL
    let logURL: URL
    /// This device's own choices (never synced). A test run has its own, emptied at every start.
    let defaults: UserDefaults
    /// Made with the watcher as its presenter, so the app does not wake itself up with its own writes.
    private lazy var coordinator = NSFileCoordinator(filePresenter: watcher)
    private var saveWork: Task<Void, Never>?
    private var watcher: FileWatcher?

    /// Where the shared file stands. Nothing is ever written to it before it has been read (or is known not to exist).
    enum FileState: Equatable {
        case ready      // read, or known not to exist
        case looking    // iCloud has not said yet whether a file exists
        case waiting    // the file exists but cannot be read right now
        case damaged    // read but damaged; its bytes are parked under Safety copies
    }
    @Published private(set) var fileState: FileState = .ready
    /// True once the shared file has been read or is known not to exist. Until then saves go to this device only.
    private var sharedLoaded = false
    /// This device holds records and went on before iCloud had listed its folder: the first write waits for that list.
    private var unlisted = false
    /// Changes that are on this device but not yet in the shared file.
    @Published private(set) var waitingToShare = false
    private var startedLooking = Date()
    /// 0.11.1: why the shared file cannot be read right now, in plain words (shown with the waiting message).
    @Published private(set) var waitReason = ""
    private var waitWhy = ""
    /// How long a wait may last before the file is read anyway, and how often it is tried again (seconds).
    var waitLimit: TimeInterval = 20
    /// The store drill only: iCloud's "newest version is here" never comes true.
    var drillNeverCurrent = false
    /// Set before making a drill device: it is born with `drillNeverCurrent` and no waiting time.
    static var drillBornNeverCurrent = false

    static let containerID = "iCloud.com.schabbauer.AMSBeastMode"
    static let fileName = "beastmode.json"
    static let localFileName = "beastmode-local.json"
    static let localFolderName = "AMSBeastMode"
    static let testSuite = "AMSBeastMode-UITest"

    /// `root` + `local` + `drillDefaults` are for tests of two "devices" on one ordinary folder.
    init(root: URL? = nil, local: URL? = nil, drillDefaults: UserDefaults? = nil) {
        let args = ProcessInfo.processInfo.arguments
        isTestRun = args.contains("-uiTesting") && drillDefaults == nil
        let d = drillDefaults ?? (isTestRun ? (UserDefaults(suiteName: Store.testSuite) ?? .standard) : .standard)
        if isTestRun { d.removePersistentDomain(forName: Store.testSuite) }
        defaults = d
        if Store.drillBornNeverCurrent, drillDefaults != nil { drillNeverCurrent = true; waitLimit = 0 }
        home = root ?? Store.defaultRoot(freshForTests: isTestRun)
        let fm = FileManager.default
        try? fm.createDirectory(at: home, withIntermediateDirectories: true)
        dataURL = home.appendingPathComponent(Store.fileName)
        let localDir = local ?? ((isTestRun || root != nil) ? home : Store.localRoot())
        try? fm.createDirectory(at: localDir, withIntermediateDirectories: true)
        localURL = localDir.appendingPathComponent(Store.localFileName)
        copiesURL = home.appendingPathComponent("Safety copies")
        logURL = home.appendingPathComponent("Log")
        try? fm.createDirectory(at: copiesURL, withIntermediateDirectories: true)
        try? fm.createDirectory(at: logURL, withIntermediateDirectories: true)
        // Live updates: another device's save shows up here by itself. (Not for tests and not for a given root.)
        if !isTestRun && root == nil {
            watcher = FileWatcher(url: dataURL) { [weak self] in Task { @MainActor in self?.loadSoon() } }
        }
        // 1. What this device itself last knew — also everything typed while iCloud was off or out of reach.
        //    Only for the SAME Apple account: after a change of account the old copy is set aside, never merged
        //    into someone else's iCloud.
        if !isTestRun {
            let account = Store.accountMark()
            let last = d.string(forKey: "accountMark")
            if let account, let last, account != last {
                for url in [localURL, localDir.appendingPathComponent(Store.fileName)] where fm.fileExists(atPath: url.path) && url != dataURL {
                    try? fm.moveItem(at: url, to: localDir.appendingPathComponent("From another iCloud account " + Store.stamp() + " " + url.lastPathComponent))
                }
                accountChanged = true
            } else {
                for url in [localURL, localDir.appendingPathComponent(Store.fileName)] where url != dataURL {
                    if let raw = try? Data(contentsOf: url), let own = try? JSONDecoder.app.decode(AppData.self, from: raw) { data = AppData.merged(data, own) }
                }
            }
            if let account { d.set(account, forKey: "accountMark") }
        }
        // 2. The shared file.
        load()
        // Tests and guide pictures: invented lists (BeastCore's Sample).
        if isTestRun && args.contains("-sample") { data = Sample.data; data.settings.lastRestoreProofAt = Date() }
        // Pictures only: "-withMusic" gives the first list an invented Spotify playlist.
        if isTestRun && args.contains("-withMusic"), !data.lists.isEmpty {
            data.lists[0].playlist = "spotify:playlist:5A3B1E00inventedPic001"; data.lists[0].playlistName = "Morning power"
        }
        // Pictures only: "-archivedOne" adds one invented archived list, so the front page shows "Archived (1)".
        if isTestRun && args.contains("-archivedOne") {
            data.lists.append(BeastList(name: "Before a trip", paint: 5, tasks: [BeastTask(name: "Pack the bag", minutes: 10), BeastTask(name: "Charge everything", minutes: 5)],
                                        order: 9, archivedAt: Date(timeIntervalSince1970: 1_796_000_000)))
            // A real one-off (one day, 18:00), so its row shows Run again (0.10).
            data.lists[data.lists.count - 1].startMinute = 18 * 60; data.lists[data.lists.count - 1].day = "2026-11-28"
        }
        if isTestRun && args.contains("-needsUpdate") { data.format = AppData.currentFormat + 1 }
        if isTestRun && args.contains("-saveProblem") { saveProblem = "The file could not be written." }
        if isTestRun && args.contains("-waitingForCloud") { fileState = .waiting; sharedLoaded = false }
    }

    /// A short mark of the Apple account iCloud is signed in to (nil when signed out or iCloud Drive is off).
    private static func accountMark() -> String? {
        guard let token = FileManager.default.ubiquityIdentityToken,
              let bytes = try? NSKeyedArchiver.archivedData(withRootObject: token, requiringSecureCoding: false) else { return nil }
        return String(Store.sha256(bytes).prefix(16))
    }
    /// True when this device was last used with another Apple account: its old local copy was set aside.
    private(set) var accountChanged = false

    static func sha256(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }

    /// This device's own folder, outside iCloud.
    private static func localRoot() -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(localFolderName)
    }

    private static func defaultRoot(freshForTests: Bool) -> URL {
        let fm = FileManager.default
        if freshForTests { return fm.temporaryDirectory.appendingPathComponent("\(testSuite)-\(UUID().uuidString)") }
        if let cloud = fm.url(forUbiquityContainerIdentifier: containerID) {
            // Not in the visible "Documents" part: the file is the app's own.
            let dir = cloud.appendingPathComponent("Data")
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
            return dir
        }
        return localRoot()
    }

    // MARK: Load & save

    /// What a look at the shared file can find.
    private enum Found { case read(AppData), damaged(Data), unreadable, absent }

    /// 0.11.1: iCloud's facts about the shared file are always asked through a NEW address. An address that is
    /// kept (as `dataURL` is, for the whole life of the app) can go on giving the answers it got the first time —
    /// "not downloaded" for ever — which is one way a device could wait without end.
    private var freshURL: URL { URL(fileURLWithPath: dataURL.path) }

    /// True when the shared file is on this device in its newest version (or we are not in iCloud at all).
    private var sharedIsLocal: Bool {
        if drillNeverCurrent { return false }
        guard inCloud else { return true }
        guard let v = try? freshURL.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]), let status = v.ubiquitousItemDownloadingStatus else { return true }
        return status == .current
    }

    private func readShared() -> Found {
        let fm = FileManager.default
        if inCloud { try? fm.startDownloadingUbiquitousItem(at: dataURL) }
        let standIn = dataURL.deletingLastPathComponent().appendingPathComponent("." + dataURL.lastPathComponent + ".icloud")
        let here = fm.fileExists(atPath: dataURL.path)
        if !here {
            // Not on this device. In iCloud (a stand-in file, or iCloud's own list says so)? Then: wait.
            guard inCloud && (fm.fileExists(atPath: standIn.path) || watcher?.cloudHasFile == true) else { return .absent }
            waitWhy = "iCloud has not sent the file to this device yet" + downloadTrouble()
            return .unreadable
        }
        // There, but iCloud still has to fetch the content: come back when it has (the watcher calls load again,
        // and since 0.11.1 the wait itself tries again every 20 seconds and then reads it anyway).
        guard sharedIsLocal else {
            let status = (try? freshURL.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]))?.ubiquitousItemDownloadingStatus
            waitWhy = (status == .downloaded ? "iCloud reports a newer copy that it has not sent yet" : "iCloud has not sent the file yet") + downloadTrouble()
            return .unreadable
        }
        var found = Found.unreadable
        var seen: String?
        var err: NSError?
        var readError: String?
        coordinator.coordinate(readingItemAt: dataURL, options: [.withoutChanges], error: &err) { url in
            let raw: Data
            do { raw = try Data(contentsOf: url) } catch { readError = error.localizedDescription; return }
            if raw.isEmpty { found = .absent; return }
            if let d = try? JSONDecoder.app.decode(AppData.self, from: raw) { found = .read(d); seen = Store.signature(url) } else { found = .damaged(raw) }
        }
        lastOpenError = err?.localizedDescription ?? readError
        if let e = lastOpenError { waitWhy = "the file could not be opened: \(e)" }
        if err == nil, case .read = found { lastSeen = seen }
        return err == nil ? found : .unreadable
    }

    /// " (the download failed: …)" when iCloud itself reports why, else nothing.
    private func downloadTrouble() -> String {
        guard let e = (try? freshURL.resourceValues(forKeys: [.ubiquitousItemDownloadingErrorKey]))?.ubiquitousItemDownloadingError else { return "" }
        return " (the download failed: \(e.localizedDescription))"
    }
    /// The last error from opening the shared file (the coordinator's, or the read's); nil when it opened.
    private var lastOpenError: String?

    // MARK: Never wait forever (0.11.1)

    private var waitingSince: Date?
    /// The file was read before, but iCloud has reported "a newer version is not here" since then.
    private var staleSince: Date?
    private var waitWork: Task<Void, Never>?
    private var ticks = 0

    /// Is there something to look after? Not read yet (waiting / looking), or read but not current any more.
    private var needsLooking: Bool {
        sharedLoaded ? staleSince != nil : (fileState == .waiting || fileState == .looking)
    }

    /// Called after every look at the shared file. While the file is not read yet — or is read but iCloud
    /// reports a newer version it does not send — the wait is looked after here: iCloud is asked again to send
    /// it and the read is tried again, and after 20 seconds it is read anyway (below). Nobody else is sure to
    /// call `load` again — iCloud's signals can stay away. Every 20 seconds while waiting; every 60 seconds
    /// once it has gone on for a while, when only looking, and when the file was read before.
    private func lookAfterTheWait() {
        if sharedLoaded, staleSince != nil, sharedIsLocal { staleSince = nil }
        guard needsLooking else {
            waitWork?.cancel(); waitWork = nil; waitingSince = nil; ticks = 0
            if waitNoteWritten { writeWaitNote(ended: true) }
            return
        }
        if !sharedLoaded { if fileState != .waiting { waitingSince = nil } else if waitingSince == nil { waitingSince = Date() } }
        guard waitWork == nil, !isTestRun else { return }
        waitWork = Task { [weak self] in
            while !Task.isCancelled {
                guard let pause = self?.nextPause() else { return }
                try? await Task.sleep(nanoseconds: UInt64(pause * 1_000_000_000))
                guard let self, !Task.isCancelled else { return }
                self.waitTick()
            }
        }
    }

    /// Seconds to the next try: never under one (a limit of 0, as in the drill, must not spin).
    private func nextPause() -> TimeInterval {
        let quick = !sharedLoaded && (fileState == .waiting ? ticks < 15 : ticks < 3) || (sharedLoaded && ticks == 0)
        return max(quick ? waitLimit : max(waitLimit, 60), 1)
    }

    /// One try. `blocking` is for the store drill (it cannot wait for an answer on another queue).
    func waitTick(blocking: Bool = false) {
        guard needsLooking else { lookAfterTheWait(); return }
        ticks += 1
        if inCloud { try? FileManager.default.startDownloadingUbiquitousItem(at: dataURL) }
        load()
        guard needsLooking else { return }
        if sharedLoaded {
            // Read before, not current for a while: read anyway, so another device's changes still arrive.
            if Date().timeIntervalSince(staleSince ?? Date()) >= waitLimit { readAnyway(blocking: blocking) }
            return
        }
        guard fileState == .waiting else { return }
        if Date().timeIntervalSince(waitingSince ?? Date()) >= waitLimit { readAnyway(blocking: blocking) }
        writeWaitNote()
    }

    /// The "Read again" button of the waiting message: one try now, the read-anyway at once — and one line
    /// that says how it stands.
    func readAgain() {
        if !sharedLoaded, fileState == .waiting {
            if inCloud { try? FileManager.default.startDownloadingUbiquitousItem(at: dataURL) }
            load()
        }
        switch fileState {
        case .ready: say("Read. Your lists are joined.")
        case .damaged: say("The shared file was read, but it is damaged. See the message at the top.")
        case .looking: say("iCloud lists no file right now. Still looking.")
        case .waiting:
            readAnyway(blocking: false)
            writeWaitNote()
            say("Asked iCloud for the file again. This can take a minute.")
        }
    }

    private var forcing: NSFileCoordinator?
    private var forcedReadAt: Date?
    private var anywayAt = Date.distantPast
    private let forceQueue = OperationQueue()
    /// iCloud's "the newest version is here" has not come true for too long: the file is read anyway, through a
    /// file coordinator — which makes iCloud fetch a file that is not on the device — away from the main thread,
    /// and given up after 45 seconds (the next try starts a new one). What is read is MERGED with what this device
    /// holds, as every read is. Nothing is written here. `gap`: not more often than this (seconds).
    private func readAnyway(blocking: Bool, gap: TimeInterval = 0) {
        guard forcing == nil, Date().timeIntervalSince(anywayAt) >= gap else { return }
        anywayAt = Date()
        let url = dataURL
        if blocking {
            var err: NSError?; var raw: Data?; var why: String?; var sig: String?
            NSFileCoordinator(filePresenter: nil).coordinate(readingItemAt: url, options: [.withoutChanges], error: &err) { u in
                do { raw = try Data(contentsOf: u); sig = Store.signature(u) } catch { why = error.localizedDescription }
            }
            tookAnyway(raw, error: err?.localizedDescription ?? why, signature: sig)
            return
        }
        let c = NSFileCoordinator(filePresenter: nil)
        forcing = c
        let intent = NSFileAccessIntent.readingIntent(with: url, options: [.withoutChanges])
        c.coordinate(with: [intent], queue: forceQueue) { err in
            var raw: Data?
            var why = err?.localizedDescription
            var sig: String?
            if err == nil { do { raw = try Data(contentsOf: intent.url); sig = Store.signature(intent.url) } catch { why = error.localizedDescription } }
            let got = raw, said = why, mark = sig
            Task { @MainActor [weak self] in
                guard let self, self.forcing === c else { return }   // given up meanwhile: a newer try is on
                self.forcing = nil
                self.tookAnyway(got, error: said, signature: mark)
            }
        }
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 45_000_000_000)
            guard let self, self.forcing === c else { return }
            self.forcing = nil
            c.cancel()
            self.lastOpenError = "iCloud did not hand the file over within 45 seconds"
            if !self.sharedLoaded { self.set(\.waitReason, "iCloud did not hand the file over within 45 seconds") }
            self.writeWaitNote()
        }
    }

    private func tookAnyway(_ raw: Data?, error: String?, signature: String?) {
        guard let raw, error == nil else {
            lastOpenError = error ?? "no answer"
            if !sharedLoaded { set(\.waitReason, "the file could not be opened: \(error ?? "no answer")") }
            writeWaitNote()
            return
        }
        lastOpenError = nil
        if raw.isEmpty {
            // An empty file is no file — exactly as for the ordinary read.
            foundAbsent()
        } else if let shared = try? JSONDecoder.app.decode(AppData.self, from: raw) {
            lastSeen = signature
            forcedReadAt = Date()
            took(shared)
        } else {
            // Never written over blind: parked, and a person decides (as for any damaged file).
            park(raw)
            if !sharedLoaded { set(\.fileState, .damaged) }
        }
        mergeConflictCopies()
        tidy()
        refreshCopies()
        refreshCloudState()
        lookAfterTheWait()
    }

    /// The shared file was read: merge, never a blind replace — anything this device changed that is not saved yet stays.
    private func took(_ shared: AppData) {
        let merged = AppData.merged(data, shared)
        let changed = merged != data
        if changed { data = merged }
        if changed || lastSynced.map({ Date().timeIntervalSince($0) > 60 }) ?? true { lastSynced = Date() }
        let first = !sharedLoaded
        sharedLoaded = true
        set(\.fileState, .ready)
        set(\.waitReason, "")
        if first || waitingToShare { scheduleSave() }
    }

    /// There is no shared file (or an empty one).
    private func foundAbsent() {
        if sharedLoaded { return }
        if !inCloud || isTestRun {
            sharedLoaded = true; set(\.fileState, .ready)
        } else if data.holdsNothing {
            // A device with nothing on it: "there is no file" is never decided by a timer or by iCloud's first
            // (often empty) answer. It stays "looking" until the file shows up — or the person says there is none.
            set(\.fileState, .looking)
        } else if watcher?.cloudListIsKnown == true || Date().timeIntervalSince(startedLooking) > 45 {
            // This device HOLDS records and iCloud lists no file: writing them cannot destroy anything.
            // Not listed yet after 45 seconds: the write itself waits until iCloud has said what exists, or a second file could stand beside the real one.
            if watcher?.cloudListIsKnown != true { unlisted = true }
            sharedLoaded = true; set(\.fileState, .ready)
            scheduleSave()
        } else {
            set(\.fileState, .looking)
        }
    }

    /// For finding out why a device waits: one small text file in the shared Log folder,
    /// "<device> <its short id> wait.txt", written anew at each try (at most every 20 seconds) and once more when
    /// the wait is over ("ready at …"). Facts about the file only — nothing of the lists. The facts are gathered
    /// here; the writing happens away from the main thread.
    private var waitNoteAt = Date.distantPast
    private var waitNoteWritten = false
    private let noteQueue = DispatchQueue(label: "beast.store.waitnote")
    private func writeWaitNote(ended: Bool = false) {
        guard !isTestRun, ended || Date().timeIntervalSince(waitNoteAt) >= min(waitLimit, 20) else { return }
        waitNoteAt = Date()
        waitNoteWritten = !ended
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [.ubiquitousItemDownloadingStatusKey, .ubiquitousItemIsDownloadingKey, .ubiquitousItemDownloadingErrorKey,
                                         .ubiquitousItemIsUploadedKey, .ubiquitousItemHasUnresolvedConflictsKey]
        let v = try? freshURL.resourceValues(forKeys: keys)
        let standIn = dataURL.deletingLastPathComponent().appendingPathComponent("." + dataURL.lastPathComponent + ".icloud")
        let f = ISO8601DateFormatter()
        let info = Bundle.main.infoDictionary
        let version = "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
        func yesNo(_ b: Bool?) -> String { b.map { $0 ? "yes" : "no" } ?? "not told" }
        let lines = [
            ended ? "AMS Beast Mode: the wait is over — ready at \(f.string(from: Date()))" : "AMS Beast Mode: this device is waiting for the shared file",
            "time: \(f.string(from: Date()))",
            "device: \(deviceName) (\(deviceID))",
            "app version: \(version)",
            "state: \(fileState), read before: \(yesNo(sharedLoaded)), waiting since: \((waitingSince ?? staleSince).map { f.string(from: $0) } ?? "-"), tries: \(ticks)",
            "reason shown: \(waitReason.isEmpty ? waitWhy : waitReason)",
            "in iCloud: \(yesNo(inCloud))",
            "file exists: \(yesNo(fm.fileExists(atPath: dataURL.path)))",
            "file size and date: \(Store.signature(dataURL) ?? "-")",
            "stand-in exists: \(yesNo(fm.fileExists(atPath: standIn.path)))",
            "downloading status: \(v?.ubiquitousItemDownloadingStatus?.rawValue ?? "not told")",
            "is downloading: \(yesNo(v?.ubiquitousItemIsDownloading))",
            "downloading error: \(v?.ubiquitousItemDownloadingError.map { "\($0.domain) \($0.code) \($0.localizedDescription)" } ?? "none")",
            "is uploaded: \(yesNo(v?.ubiquitousItemIsUploaded))",
            "unresolved conflicts: \(yesNo(v?.ubiquitousItemHasUnresolvedConflicts))",
            "error opening the file: \(lastOpenError ?? "none")",
            "read-anyway under way: \(yesNo(forcing != nil)), last read-anyway that worked: \(forcedReadAt.map { f.string(from: $0) } ?? "never")",
            "iCloud's list is known: \(yesNo(watcher?.cloudListIsKnown)), holds the file: \(yesNo(watcher?.cloudHasFile))",
            "lists on this device: \(data.lists.count) (on the front page: \(data.liveLists.count)), runs: \(data.runs.count)",
            "changes waiting to be shared: \(yesNo(waitingToShare))",
        ]
        let name = deviceName.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        let url = logURL.appendingPathComponent("\(name) \(deviceID) wait.txt")
        let text = lines.joined(separator: "\n") + "\n"
        noteQueue.async { try? text.write(to: url, atomically: true, encoding: .utf8) }
    }

    // MARK: Sharing after a read-anyway (0.11.1) — never on the main thread

    private var sharing: NSFileCoordinator?
    /// What an off-the-main-thread write found and did.
    private struct Shared { var merged: AppData?; var damaged: Data?; var blocked = false; var held = false; var problem: String?; var signature: String? }

    /// The write that follows a read-anyway, while iCloud still reports "a newer version is not here". A merging
    /// write makes iCloud fetch that version first, which can take long — so it runs away from the main thread,
    /// one at a time, and is given up after 30 seconds (the change stays on this device and is tried again).
    /// The same rules as `saveNow`: merged with what is on disk, never over bytes that cannot be read, never over
    /// a newer format.
    private func shareAnyway() {
        guard sharing == nil else { waitingToShare = true; return }
        waitingToShare = true
        let mine = data
        let copies = copiesURL
        let c = NSFileCoordinator(filePresenter: watcher)
        sharing = c
        let intent = NSFileAccessIntent.writingIntent(with: dataURL, options: .forMerging)
        c.coordinate(with: [intent], queue: forceQueue) { err in
            var r = Shared()
            if let err { r.problem = err.localizedDescription } else {
                let url = intent.url
                var toWrite = mine
                var go = true
                if FileManager.default.fileExists(atPath: url.path) {
                    if let raw = try? Data(contentsOf: url) {
                        if let onDisk = try? JSONDecoder.app.decode(AppData.self, from: raw) { toWrite = AppData.merged(onDisk, toWrite) }
                        else if !raw.isEmpty {
                            // Damaged since the last good read: its bytes are parked HERE, before anything is
                            // written over them (as the ordinary save does). Cannot be parked: not written over.
                            let name = "Could not be read " + SHA256.hash(data: raw).map { String(format: "%02x", $0) }.joined().prefix(8) + ".json"
                            let park = copies.appendingPathComponent(name)
                            if !FileManager.default.fileExists(atPath: park.path) {
                                do { try raw.write(to: park, options: .atomic) } catch { r.problem = "The damaged file could not be set aside: \(error.localizedDescription)"; go = false }
                            }
                            r.damaged = raw
                        }
                    } else { r.blocked = true; go = false }   // there, but not readable now
                }
                if go, toWrite.format > AppData.currentFormat { r.held = true; r.merged = toWrite; go = false }
                if go {
                    do {
                        try JSONEncoder.app.encode(toWrite).write(to: url, options: [.atomic, .completeFileProtectionUnlessOpen])
                        r.merged = toWrite; r.signature = Store.signature(url)
                    } catch { r.problem = error.localizedDescription }
                }
            }
            let result = r
            Task { @MainActor [weak self] in
                guard let self, self.sharing === c else { return }   // given up meanwhile
                self.sharing = nil
                self.sharedAnyway(result, mine: mine)
            }
        }
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 30_000_000_000)
            guard let self, self.sharing === c else { return }
            self.sharing = nil
            c.cancel()
            self.waitingToShare = true   // kept on this device; tried again
            self.noteSave("iCloud did not take the change within 30 seconds; it stays on this device and is tried again.")
            self.retrySoon()
            self.refreshCloudState()
        }
    }

    private func sharedAnyway(_ r: Shared, mine: AppData) {
        if r.damaged != nil { refreshCopies() }   // parked inside the write, before it wrote: show it under Safety copies
        if r.blocked { waitingToShare = true; retrySoon(); refreshCloudState(); return }
        if r.held, let merged = r.merged { data = AppData.merged(data, merged); refreshCloudState(); return }
        if let problem = r.problem { waitingToShare = true; retrySoon(); noteSave(problem); refreshCloudState(); return }
        if let merged = r.merged {
            lastSeen = r.signature
            let changedMeanwhile = data != mine
            let joined = AppData.merged(data, merged)
            if joined != data { data = joined }
            writeLocal(); setAsideOfflineFile()
            // Changed here while the write was out: that change still has to go.
            if changedMeanwhile { waitingToShare = true; scheduleSave() } else { set(\.waitingToShare, false) }
        }
        noteSave(nil)
        dailySafetyCopy()
        refreshCloudState()
    }

    /// iCloud's signals come in bursts (upload progress, then "uploaded", each twice): one look for the whole burst.
    private var loadWork: Task<Void, Never>?
    func loadSoon() {
        loadWork?.cancel()
        loadWork = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard !Task.isCancelled else { return }
            self?.load()
        }
    }

    /// Size + date of the shared file as last read or written here. The same again = nothing new to read.
    private var lastSeen: String?
    nonisolated static func signature(_ url: URL) -> String? {
        // Asked of the disk each time (a URL keeps old answers about its file).
        guard let a = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = a[.size] as? Int, let date = a[.modificationDate] as? Date else { return nil }
        return "\(size)-\(date.timeIntervalSinceReferenceDate)"
    }
    /// Sets a published value only when it really changes: every published change redraws every screen.
    private func set<T: Equatable>(_ path: ReferenceWritableKeyPath<Store, T>, _ value: T) {
        if self[keyPath: path] != value { self[keyPath: path] = value }
    }

    func load() {
        // Nothing new since the last read or write here (e.g. iCloud reporting on our own upload): no re-read,
        // no redraw. Conflict copies are still looked at.
        if sharedLoaded, fileState == .ready, !waitingToShare, staleSince == nil, sharedIsLocal, let seen = lastSeen, Store.signature(dataURL) == seen,
           NSFileVersion.unresolvedConflictVersionsOfItem(at: dataURL)?.isEmpty ?? true {
            refreshCloudState()
            return
        }
        switch readShared() {
        case .read(let shared):
            staleSince = nil
            took(shared)
        case .damaged(let raw):
            // Never written over blind: its bytes are parked (once per content), and a person decides.
            park(raw)
            if !sharedLoaded { set(\.fileState, .damaged) }
        case .unreadable:
            if !sharedLoaded { set(\.fileState, .waiting); set(\.waitReason, waitWhy) }
            else {
                // Read before, but not current now. If that lasts, the file is read anyway (at most every 20 s
                // from here; the ticker goes on every 60 s), so another device's changes still arrive.
                if staleSince == nil { staleSince = Date() }
                if Date().timeIntervalSince(staleSince ?? Date()) >= waitLimit, !isTestRun, !drillNeverCurrent { readAnyway(blocking: false, gap: 20) }
            }
        case .absent:
            foundAbsent()
        }
        mergeConflictCopies()
        set(\.syncPlace, inCloud ? "iCloud" : "This device")
        tidy()
        refreshCopies()
        refreshCloudState()
        lookAfterTheWait()
    }

    /// The person says there is nothing from before (only offered after iCloud has had its time to answer).
    func startWithoutWaiting() {
        guard fileState == .looking else { return }
        // Nothing is written until iCloud has said what exists: a real file found later is merged, never doubled.
        unlisted = true
        sharedLoaded = true
        fileState = .ready
        lookAfterTheWait()   // the looking is over: its ticker stops
    }

    /// The shared file is damaged and the person chose to go on with what this device holds.
    func keepThisDevice() {
        guard fileState == .damaged else { return }
        sharedLoaded = true
        fileState = .ready
        lookAfterTheWait()
        saveNow()
    }

    /// Parks bytes that could not be read, once per content (named by their fingerprint, so they never pile up).
    private func park(_ raw: Data) {
        let url = copiesURL.appendingPathComponent("Could not be read " + Store.sha256(raw).prefix(8) + ".json")
        if !FileManager.default.fileExists(atPath: url.path) { try? raw.write(to: url, options: .atomic) }
    }

    /// Removed records lose their content after 30 days (the empty tombstone stays for good).
    private func tidy() {
        let t = DataGuard.blankOldTombstones(data)
        if t.changed { data = t.data; scheduleSave() }
    }

    /// One plain line when something about saving needs saying; nil when all is well.
    var storageNotice: String? {
        switch fileState {
        case .looking: return "Looking for your lists in iCloud …"
        case .waiting:
            return "Waiting for iCloud: your lists are there but have not reached this device yet. What you change is kept here and joins them as soon as they can be read."
                + (waitReason.isEmpty ? "" : " Why: \(waitReason). The app tries again every 20 seconds.")
        case .damaged: return "The shared file could not be read. It is kept untouched under Settings › Safety copies. What you change is kept on this device until you have put a copy back."
        case .ready:
            if !inCloud && !isTestRun { return "Kept on this device only: iCloud Drive is not on for the app." }
            if accountChanged { return "This device changed its iCloud account. What was here from the other account is set aside and was not brought over." }
            if data.unreadableCount > 0 { return "\(data.unreadableCount) \(data.unreadableCount == 1 ? "entry" : "entries") in the file could not be read. They stay in the file untouched and are not shown." }
            if waitingToShare { return "Changes are waiting to reach iCloud." }
            return nil
        }
    }

    var inCloud: Bool { dataURL.path.contains("Mobile Documents") }

    func refreshCloudState() {
        guard inCloud else { set(\.cloudState, "Not in iCloud — turn on iCloud Drive for the app on every device"); return }
        let keys: Set<URLResourceKey> = [.ubiquitousItemDownloadingStatusKey, .ubiquitousItemIsDownloadingKey, .ubiquitousItemIsUploadingKey,
                                         .ubiquitousItemIsUploadedKey, .ubiquitousItemDownloadingErrorKey, .ubiquitousItemUploadingErrorKey]
        set(\.cloudState, Store.cloudWords(try? freshURL.resourceValues(forKeys: keys)))
    }
    private static func cloudWords(_ v: URLResourceValues?) -> String {
        guard let v else { return "No shared file yet" }
        if let e = v.ubiquitousItemUploadingError { return "The upload failed: \(e.localizedDescription)" }
        if let e = v.ubiquitousItemDownloadingError { return "The download failed: \(e.localizedDescription)" }
        if v.ubiquitousItemIsDownloading == true { return "Downloading…" }
        if v.ubiquitousItemIsUploading == true { return "Uploading…" }
        if let s = v.ubiquitousItemDownloadingStatus, s != .current { return "A newer version is waiting in iCloud" }
        if v.ubiquitousItemIsUploaded == false { return "Waiting to upload" }
        return "Up to date"
    }

    private var hasNewestVersion: Bool {
        guard inCloud, let v = try? freshURL.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey, .ubiquitousItemIsDownloadingKey]) else { return true }
        return v.ubiquitousItemIsDownloading != true && (v.ubiquitousItemDownloadingStatus ?? .current) == .current
    }

    /// When two devices write at the same moment, iCloud keeps one write as the file and sets the other aside
    /// as a "conflict copy" nobody sees. Every copy set aside is merged in here, then cleared.
    private func mergeConflictCopies() {
        guard !isTestRun, inCloud else { return }
        let copies = NSFileVersion.unresolvedConflictVersionsOfItem(at: dataURL) ?? []
        guard !copies.isEmpty else { return }
        var merged = 0
        for v in copies {
            // A copy that cannot be read NOW (not fetched yet) stays where it is — it is another device's save.
            guard let raw = try? Data(contentsOf: v.url) else { continue }
            if let other = try? JSONDecoder.app.decode(AppData.self, from: raw) {
                data = AppData.merged(data, other)
                merged += 1
            } else if !raw.isEmpty {
                park(raw)
            }
            v.isResolved = true
            try? v.remove()
        }
        if merged > 0 { conflictsMerged += merged; scheduleSave() }
    }

    /// Settings › Sync now (and every return to the app): fetch the newest version, merge it in, write the result back.
    func syncNow() {
        guard !syncing else { return }
        syncing = true
        Task { [weak self] in
            guard let self else { return }
            if inCloud {
                try? FileManager.default.startDownloadingUbiquitousItem(at: dataURL)
                for _ in 0..<20 where !hasNewestVersion {
                    refreshCloudState()
                    try? await Task.sleep(nanoseconds: 500_000_000)
                }
            }
            saveWork?.cancel()
            load()
            saveNow()
            lastSynced = Date()
            refreshCloudState()
            syncing = false
        }
    }

    func scheduleSave() {
        saveWork?.cancel()
        saveWork = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    /// Writes this device's own copy (always), then the shared file — merged with what is there, and never over a
    /// file that exists but could not be read.
    func saveNow() {
        data.savedAt = .stamp
        writeLocal()
        guard sharedLoaded else { waitingToShare = true; refreshCloudState(); return }
        // A file that holds nothing is never written: it could only ever replace something.
        guard !data.holdsNothing else { refreshCloudState(); return }
        // No file on this device, but iCloud has one or has not said yet: ask for it, write later (the change is stored
        // on this device). Writing now would make a second file beside the real one.
        let standIn = dataURL.deletingLastPathComponent().appendingPathComponent("." + dataURL.lastPathComponent + ".icloud")
        if inCloud, !FileManager.default.fileExists(atPath: dataURL.path),
           FileManager.default.fileExists(atPath: standIn.path) || watcher?.cloudHasFile == true || (unlisted && watcher?.cloudListIsKnown != true) {
            try? FileManager.default.startDownloadingUbiquitousItem(at: dataURL)
            waitingToShare = true; retrySoon(); refreshCloudState(); return
        }
        // iCloud has a newer version that is not on this device yet: fetch it first, write afterwards.
        // 0.11.1: not forever. When that has lasted 20 seconds, the file is read anyway (which makes iCloud fetch
        // it) and merged; right after such a read the write goes ahead — it merges with what is on disk in any case.
        let justRead = forcedReadAt.map { Date().timeIntervalSince($0) < 30 } ?? false
        guard sharedIsLocal || justRead else {
            try? FileManager.default.startDownloadingUbiquitousItem(at: dataURL)
            if heldBackSince == nil { heldBackSince = Date() }
            // (Not more often than once a minute: the held save comes round every 20 seconds.)
            if Date().timeIntervalSince(heldBackSince ?? Date()) >= waitLimit, !isTestRun, !drillNeverCurrent { readAnyway(blocking: false, gap: 60) }
            waitingToShare = true; retrySoon(); refreshCloudState(); return
        }
        heldBackSince = nil
        // Still "not current", but just read anyway: this write may have to wait for iCloud — never on the main thread.
        if !sharedIsLocal, !drillNeverCurrent { shareAnyway(); return }
        var toWrite = data
        var err: NSError?
        var problem: String?
        var held = false
        var blocked = false
        var written: String?
        let fm = FileManager.default
        coordinator.coordinate(writingItemAt: dataURL, options: .forMerging, error: &err) { url in
            if fm.fileExists(atPath: url.path) {
                guard let raw = try? Data(contentsOf: url) else { blocked = true; return }   // there, but not readable now
                if let onDisk = try? JSONDecoder.app.decode(AppData.self, from: raw) {
                    toWrite = AppData.merged(onDisk, toWrite)
                } else if !raw.isEmpty {
                    // Damaged since this device last read it. Its bytes are parked first; this device holds
                    // everything from its last good read, so writing is safe.
                    park(raw)
                }
            }
            // A file a newer version saved is never written by this older one.
            guard toWrite.format <= AppData.currentFormat else { held = true; return }
            do { try JSONEncoder.app.encode(toWrite).write(to: url, options: [.atomic, .completeFileProtectionUnlessOpen]); written = Store.signature(url) } catch { problem = error.localizedDescription }
        }
        if problem == nil, err == nil, let written { lastSeen = written }
        if let err { problem = err.localizedDescription }
        if blocked {
            // Not a failure to alarm anyone about: the change IS stored on this device.
            waitingToShare = true
            retrySoon()
            refreshCloudState()
            return
        }
        if held { data = toWrite; refreshCloudState(); return }
        if problem == nil { if toWrite != data { data = toWrite }; set(\.waitingToShare, false); writeLocal(); setAsideOfflineFile() } else { waitingToShare = true; retrySoon() }
        noteSave(problem)
        dailySafetyCopy()
        refreshCloudState()
    }

    private func writeLocal() {
        guard !isTestRun, !needsUpdate, localURL != dataURL, let bytes = try? JSONEncoder.app.encode(data) else { return }
        try? bytes.write(to: localURL, options: [.atomic, .completeFileProtectionUnlessOpen])
    }

    /// A file written while iCloud was off has now been merged into the shared file: it is kept as a named copy.
    private func setAsideOfflineFile() {
        let offline = localURL.deletingLastPathComponent().appendingPathComponent(Store.fileName)
        guard offline != dataURL, FileManager.default.fileExists(atPath: offline.path) else { return }
        try? FileManager.default.moveItem(at: offline, to: copiesURL.appendingPathComponent("Saved without iCloud " + Store.stamp() + ".json"))
    }

    /// Since when a save has been held back because iCloud reports a newer version it does not send.
    private var heldBackSince: Date?
    private var retryWork: Task<Void, Never>?
    private func retrySoon() {
        retryWork?.cancel()
        retryWork = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 20_000_000_000)
            guard !Task.isCancelled else { return }
            self?.load()
            if self?.waitingToShare == true { self?.saveNow() }
        }
    }

    private func noteSave(_ problem: String?) {
        if isTestRun && ProcessInfo.processInfo.arguments.contains("-saveProblem") { return }
        if problem != nil, saveProblem == nil { say("Could not reach iCloud. Your changes are kept on this device.") }
        if saveProblem != problem { saveProblem = problem }
    }

    // MARK: Safety copies — each one is read back before it counts

    private func dailySafetyCopy() {
        let url = copiesURL.appendingPathComponent("Daily " + Moment.localDay() + ".json")
        guard !FileManager.default.fileExists(atPath: url.path), !data.isEmpty else { return }
        writeCopy(to: url)
    }

    @discardableResult
    func writeCopy(named: String? = nil, to target: URL? = nil) -> Bool {
        let url = target ?? copiesURL.appendingPathComponent((named ?? "Copy") + " " + Store.stamp() + ".json")
        guard !needsUpdate else { return false }
        guard let payload = try? JSONEncoder.app.encode(data) else { return false }
        try? payload.write(to: url, options: .atomic)
        // Proved: read back, decoded, and the same number of every kind of record.
        guard let back = try? Data(contentsOf: url), let decoded = try? JSONDecoder.app.decode(AppData.self, from: back), decoded.counts == data.counts else {
            try? FileManager.default.removeItem(at: url)
            return false
        }
        pruneCopies()
        refreshCopies()
        return true
    }

    /// "2026-11-09T13.07.08" — a moment that is safe in a file name.
    static func stamp() -> String {
        Date().formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false)).replacingOccurrences(of: ":", with: ".")
    }

    /// Daily copies: keep 60. Named copies ("Before putting back"): keep all.
    private func pruneCopies() {
        let all = (try? FileManager.default.contentsOfDirectory(at: copiesURL, includingPropertiesForKeys: nil)) ?? []
        let old = all.filter { $0.lastPathComponent.hasPrefix("Daily ") }.sorted { $0.lastPathComponent > $1.lastPathComponent }.dropFirst(60)
        for u in old { try? FileManager.default.removeItem(at: u) }
    }

    func refreshCopies() {
        set(\.safetyCopies, ((try? FileManager.default.contentsOfDirectory(at: copiesURL, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [])
            .filter { $0.pathExtension == "json" }
            .sorted { (mod($0) ?? .distantPast) > (mod($1) ?? .distantPast) })
    }
    func mod(_ u: URL) -> Date? { (try? u.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate }

    /// What a safety copy holds (nil when it cannot be read) — to show "4 lists, 12 Beast Modes" before putting back.
    func peek(_ url: URL) -> AppData? {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder.app.decode(AppData.self, from: $0) }
    }

    /// Puts everything back as it was in the copy — after keeping a copy of now. The restored records are stamped
    /// "now" so they hold on every device; what exists now but not in the copy is removed with a tombstone.
    @discardableResult
    func restore(from url: URL) -> Bool {
        guard !needsUpdate, let incoming = peek(url) else { return false }
        if !data.isEmpty, !writeCopy(named: "Before putting back") {
            say("Could not keep a copy of now. Nothing was put back.")
            return false
        }
        let r = DataGuard.restored(copy: incoming, current: data)
        data = r.data
        log(ChangeLine(device: deviceName, kind: "Safety copy", recordID: url.lastPathComponent, action: "put back",
                       changes: ["copy: \(url.deletingPathExtension().lastPathComponent)", "records back: \(r.broughtBack)", "records made after the copy and removed: \(r.removed)"]))
        if fileState == .damaged { sharedLoaded = true; fileState = .ready }     // the person chose what the file shall hold
        saveNow()
        say(r.removed > 0 ? "Put back. \(r.removed) made after the copy \(r.removed == 1 ? "was" : "were") removed." : "Put back.")
        return true
    }

    /// The proof: a fresh copy is written, read back byte for byte, decoded, and counted.
    func proveRestore() -> Bool {
        let url = copiesURL.appendingPathComponent("Proof " + Store.stamp() + ".json")
        guard writeCopy(to: url), let onDisk = try? Data(contentsOf: url), let expected = try? JSONEncoder.app.encode(data),
              let back = try? JSONDecoder.app.decode(AppData.self, from: onDisk) else { return false }
        let same = onDisk == expected && back.counts == data.counts && back.unreadableCount == data.unreadableCount
        if same { updateSettings { $0.lastRestoreProofAt = .stamp } }
        return same
    }

    // MARK: Lists and finished Beast Modes — every change is stamped, logged and saved

    /// Saves a list, new or changed (found by its id). A new list goes last. A removed list handed in with
    /// `removedAt = nil` is back — that is what Undo does.
    /// False when it was not saved: 7 lists are there already (also when another device added one meanwhile).
    @discardableResult
    func save(_ list: BeastList) -> Bool {
        var l = list
        // 0.8: only the lists on the front page count towards seven; an archived list is saved whatever their number.
        let isThere = data.lists.contains { $0.id == l.id && !$0.isRemoved && !$0.isArchived }
        if !isThere, !l.isRemoved, !l.isArchived, data.isFull {
            say("7 of 7 lists. Archive or remove one to add another."); return false
        }
        if !data.lists.contains(where: { $0.id == l.id }) { l.order = (data.liveLists.map(\.order).max() ?? -1) + 1 }
        return put(l, in: \.lists)
    }
    /// Removes a list with a tombstone, so the removal reaches the other devices too. Its finished Beast Modes stay.
    func remove(_ list: BeastList) { remove(list.id, in: \.lists) }

    // MARK: Archive (0.8)

    /// For a tapped reminder (or a start) of a list that is not on the front page: one plain line why.
    func whyNotThere(_ id: UUID) -> String {
        if let l = data.lists.first(where: { $0.id == id && !$0.isRemoved }), l.isArchived {
            return "\(l.name.isEmpty ? "That list" : l.name) is archived. Bring it back from Archived to start it."
        }
        return "That list is not there any more."
    }

    /// The archived lists, newest archived first.
    var archived: [BeastList] { data.archivedLists }

    /// Archives a list as it is stored: off the front page, no reminders, no Siri start, not one of the seven; its
    /// calendar event is taken out. Its finished Beast Modes stay in the log. The message carries Undo.
    /// `announce: false` (0.9, a one-off list archived by itself after its run): no message — the summary says it.
    /// True when it was archived.
    @discardableResult
    func archive(_ list: BeastList, announce: Bool = true) -> Bool {
        guard var l = data.lists.first(where: { $0.id == list.id && !$0.isRemoved && !$0.isArchived }) else { return false }
        l.archivedAt = Date.stamp
        guard put(l, in: \.lists, action: announce ? "archived" : "archived after its run") else { return false }
        let name = l.name.isEmpty ? "The list" : l.name
        if announce { say("\(name) archived.") { [weak self] in self?.bringBack(l) } }
        guard l.calendarEventID != nil else { return true }
        Task { @MainActor in
            // An archived list is "not in the calendar": this takes its event out. On trouble the event's name is kept for a later try.
            let result = await CalendarSync.apply(l)
            if result.eventID != l.calendarEventID, var now = self.data.lists.first(where: { $0.id == l.id && !$0.isRemoved && $0.isArchived }) {
                now.calendarEventID = result.eventID
                self.save(now)
            }
            if let p = result.problem { self.say(p) }
        }
        return true
    }

    /// Brings an archived list back to the front page, last in the row; with "Show in Calendar" on it gets its
    /// event again. False (with a line on screen) when seven lists are there already.
    @discardableResult
    func bringBack(_ list: BeastList) -> Bool {
        guard var l = data.lists.first(where: { $0.id == list.id && !$0.isRemoved && $0.isArchived }) else { return false }
        guard !data.isFull else { say("7 of 7 lists. Archive or remove one first."); return false }
        l.archivedAt = nil
        l.order = (data.liveLists.map(\.order).max() ?? -1) + 1
        guard put(l, in: \.lists, action: "brought back") else { return false }
        say("\(l.name.isEmpty ? "The list" : l.name) is back.")
        guard l.inCalendar else { return true }
        Task { @MainActor in
            let result = await CalendarSync.apply(l)
            if var now = self.lists.first(where: { $0.id == l.id }), result.eventID != now.calendarEventID || (result.eventID == nil && now.inCalendar) {
                now.calendarEventID = result.eventID
                if result.eventID == nil { now.inCalendar = false }
                self.save(now)
            }
            if let p = result.problem { self.say(p) }
        }
        return true
    }

    /// The lists in a new order: the ids as they now stand, first to last. Only lists that moved are stamped.
    func reorder(_ ids: [UUID]) {
        guard !needsUpdate else { say("Update this device first."); return }
        let now = Date.stamp
        var all = data.lists
        var lines: [ChangeLine] = []
        // Lists not named (there should be none) keep their turn after the named ones.
        let rest = data.liveLists.map(\.id).filter { !ids.contains($0) }
        for (place, id) in (ids + rest).enumerated() {
            guard let i = all.firstIndex(where: { $0.id == id && !$0.isRemoved }), all[i].order != place else { continue }
            let before = all[i]
            all[i].order = place; all[i].changedAt = now
            if let l = ChangeLog.line(before: before, after: all[i], device: deviceName, now: now) { lines.append(l) }
        }
        guard !lines.isEmpty else { return }
        data.lists = all
        log(lines)
        scheduleSave()
    }

    /// Keeps a finished Beast Mode.
    func add(_ run: RunRecord) { put(run, in: \.runs) }
    /// True when the run was really removed (false: this device needs an update, or it was not there / already gone).
    @discardableResult
    func remove(_ run: RunRecord) -> Bool { remove(run.id, in: \.runs) }

    /// Saves a record (new or changed): stamps it, writes the log line, saves.
    @discardableResult
    private func put<T: Record>(_ record: T, in path: WritableKeyPath<AppData, [T]>, action: String? = nil) -> Bool {
        guard !needsUpdate else { say("Update this device first."); return false }
        var r = record
        let now = Date.stamp
        let before = data[keyPath: path].first { $0.id == r.id }
        // Another device changed this record while it was open in a form here. This version is saved (it is what
        // the person at this device just chose); the other one is in the log as "before".
        if let before, !before.isRemoved, before.changedAt.timeIntervalSince(record.changedAt) > 1, action == nil {
            say("This was changed on another device while you edited. Your version is saved.")
        }
        r.changedAt = now
        if let i = data[keyPath: path].firstIndex(where: { $0.id == r.id }) { data[keyPath: path][i] = r } else { data[keyPath: path].append(r) }
        let wasGone = before?.isRemoved == true && !r.isRemoved
        log(ChangeLog.line(before: before, after: r, action: action ?? (wasGone ? "put back" : nil), device: deviceName, now: now))
        data.savedAt = now
        scheduleSave()
        return true
    }

    @discardableResult
    private func remove<T: Record>(_ id: UUID, in path: WritableKeyPath<AppData, [T]>) -> Bool {
        guard !needsUpdate else { say("Update this device first."); return false }
        guard let i = data[keyPath: path].firstIndex(where: { $0.id == id }), !data[keyPath: path][i].isRemoved else { return false }
        let before = data[keyPath: path][i]
        let now = Date.stamp
        var gone = before
        gone.removedAt = now; gone.changedAt = now
        data[keyPath: path][i] = gone
        log(ChangeLog.line(before: before, after: gone, device: deviceName, now: now))
        data.savedAt = now
        scheduleSave()
        return true
    }

    func updateSettings(_ change: (inout AppSettings) -> Void) {
        guard !needsUpdate else { return }
        change(&data.settings)
        data.settings.modifiedAt = .stamp
        scheduleSave()
    }

    // MARK: The change log (one text file per device and month)

    var deviceName: String {
        #if os(iOS)
        return UIDevice.current.name
        #else
        return Host.current().localizedName ?? "Mac"
        #endif
    }

    /// The folder of this device's own copy (outside iCloud).
    var localCopyFolder: URL { localURL.deletingLastPathComponent() }

    /// A short id of this device that never changes — two devices must never write the same log file.
    private var deviceID: String {
        if let have = defaults.string(forKey: "deviceID") { return have }
        let made = String(UUID().uuidString.prefix(6)).lowercased()
        defaults.set(made, forKey: "deviceID")
        return made
    }

    /// Lines that could not be written yet (the file was out of reach); they go out with the next ones.
    private var heldLogLines: [ChangeLine] = []

    private func log(_ line: ChangeLine?) { if let line { log([line]) } }
    private func log(_ newLines: [ChangeLine]) {
        guard !isTestRun else { return }
        let lines = heldLogLines + newLines
        guard !lines.isEmpty else { return }
        let url = logURL.appendingPathComponent(ChangeLog.fileName(device: deviceName + " " + deviceID))
        let text = lines.compactMap { (try? JSONEncoder.line.encode($0)).flatMap { String(data: $0, encoding: .utf8) } }.joined(separator: "\n") + "\n"
        guard let bytes = text.data(using: .utf8) else { return }
        var written = false
        var err: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forMerging, error: &err) { u in
            if FileManager.default.fileExists(atPath: u.path) {
                // Only ever ADDED to. If it cannot be opened now, the lines wait.
                guard let h = try? FileHandle(forWritingTo: u) else { return }
                defer { try? h.close() }
                guard (try? h.seekToEnd()) != nil, (try? h.write(contentsOf: bytes)) != nil else { return }
                written = true
            } else {
                written = (try? bytes.write(to: u, options: [.withoutOverwriting, .completeFileProtectionUnlessOpen])) != nil
            }
        }
        heldLogLines = written ? [] : Array(lines.suffix(5000))
    }

    /// Every log line from every device, newest first. Read in the background by the screen that shows it.
    nonisolated func readLog(limit: Int = 2000) -> [ChangeLine] {
        let files = (try? FileManager.default.contentsOfDirectory(at: logURL, includingPropertiesForKeys: nil)) ?? []
        var out: [ChangeLine] = []
        for f in files where f.pathExtension == "jsonl" {
            guard let text = try? String(contentsOf: f, encoding: .utf8) else { continue }
            for l in text.split(separator: "\n") {
                if let line = try? JSONDecoder.app.decode(ChangeLine.self, from: Data(l.utf8)) { out.append(line) }
            }
        }
        return Array(out.sorted { $0.at > $1.at }.prefix(limit))
    }

    // MARK: Toast

    /// The one short message at the bottom of the screen. With `undo`, the message carries an Undo button.
    func say(_ text: String, undo: (() -> Void)? = nil) {
        toastWork?.cancel()
        withAnimation { toast = Toast(text: text, undo: undo) }
        toastWork = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard !Task.isCancelled else { return }
            withAnimation { self?.toast = nil }
        }
    }
    func hideToast() { toastWork?.cancel(); withAnimation { toast = nil } }
}

// MARK: - 0.7: the proof photo of a finished Beast Mode
// One JPEG per run in `<home>/Photos/<run id>.jpg` (in iCloud when the store is). The run keeps only the file's
// name. Photos are never in the safety copies (those are the JSON file only) and never in the change log.
extension Store {
    /// The folder of the proof photos.
    var photosFolder: URL { home.appendingPathComponent("Photos") }

    /// Only a plain file name in the Photos folder — never a path that could point elsewhere.
    nonisolated static func safePhotoName(_ name: String) -> Bool {
        !name.isEmpty && !name.hasPrefix(".") && !name.contains("/") && !name.contains("\\") && name.hasSuffix(".jpg")
    }

    /// Where the run's photo lives; nil when it has none.
    func photoURL(for run: RunRecord) -> URL? {
        guard let name = run.photo, Store.safePhotoName(name) else { return nil }
        return photosFolder.appendingPathComponent(name)
    }

    /// Saves a changed finished Beast Mode the way `add` does: stamped, logged, merged and saved.
    func update(_ run: RunRecord) { put(run, in: \.runs) }

    /// Writes the photo (already made small) and then saves the run with its name and a new stamp, so the other
    /// device learns of it. On failure: one plain sentence, and nothing changes.
    @discardableResult
    func setPhoto(_ jpeg: Data, for runID: UUID) async -> Bool {
        guard !needsUpdate else { say("Update this device first."); return false }
        guard data.run(runID) != nil else { say("The photo could not be kept."); return false }
        let name = runID.uuidString + ".jpg"
        let folder = photosFolder
        let ok = await Task.detached(priority: .userInitiated) { Store.writePhoto(jpeg, named: name, in: folder) }.value
        guard ok, var now = data.run(runID) else { say("The photo could not be kept."); return false }
        now.photo = name
        update(now)
        return true
    }

    /// Takes the photo away from the run. `removed` = it is gone; `bytes` = what it was (for Undo), when it could be read.
    func removePhoto(for runID: UUID) async -> (removed: Bool, bytes: Data?) {
        guard !needsUpdate else { say("Update this device first."); return (false, nil) }
        guard let run = data.run(runID), let url = photoURL(for: run) else { return (false, nil) }
        let bytes = await Task.detached(priority: .userInitiated) { Store.readPhoto(at: url) }.value
        let gone = await Task.detached(priority: .userInitiated) { Store.deletePhoto(at: url) }.value
        guard gone, var now = data.run(runID) else { say("The photo could not be removed."); return (false, nil) }
        now.photo = nil
        update(now)
        return (true, bytes)
    }

    /// Removes the photo file of a run that was removed from the log (the run's tombstone keeps the name).
    func removePhotoFile(of run: RunRecord) {
        guard let url = photoURL(for: run) else { return }
        Task.detached(priority: .utility) { _ = Store.deletePhoto(at: url) }
    }

    /// Clears the files of removed runs — never one that a live run points to. Only once the shared file is read.
    func tidyPhotos() -> Bool {
        guard fileState == .ready, !needsUpdate else { return false }
        let liveRuns = data.runs.filter { !$0.isRemoved }
        let live = Set(liveRuns.compactMap(\.photo)).union(liveRuns.map { $0.id.uuidString + ".jpg" })
        // A removed run's photo by its name — and by its id, in case the name never reached this device.
        let removed = data.runs.filter(\.isRemoved)
        // By id only for runs removed more than a day ago: a photo added on the other device before it heard of the
        // removal may still win the merge and bring the run back (re-review).
        let dayAgo = Date().addingTimeInterval(-86_400)
        let gone = Set(removed.compactMap(\.photo)).union(removed.filter { ($0.removedAt ?? $0.changedAt) < dayAgo }.map { $0.id.uuidString + ".jpg" })
            .subtracting(live).filter(Store.safePhotoName)
        let folder = photosFolder
        if !gone.isEmpty {
            Task.detached(priority: .utility) {
                let fm = FileManager.default
                for name in gone {
                    let url = folder.appendingPathComponent(name)
                    // Only where there is a file (or iCloud's stand-in for it): no coordinated work for nothing.
                    guard fm.fileExists(atPath: url.path) || fm.fileExists(atPath: folder.appendingPathComponent("." + name + ".icloud").path) else { continue }
                    _ = Store.deletePhoto(at: url)
                }
            }
        }
        return true
    }

    /// Photos kept while iCloud was off sit in this device's own Photos folder: once the store is in iCloud they
    /// move into the iCloud Photos folder (coordinated, off the main thread). A file whose name is already there
    /// is never overwritten — it stays where it was.
    func movePhotosIntoCloud() {
        // Never after a change of iCloud account (what was here belongs to the other account), only once the shared
        // file is read, and only the photos a live run of this data points to (re-review).
        guard inCloud, !isTestRun, !accountChanged, fileState == .ready, !needsUpdate else { return }
        let from = localCopyFolder.appendingPathComponent("Photos")
        let to = photosFolder
        guard from.standardizedFileURL != to.standardizedFileURL else { return }
        let wanted = Set(data.runs.filter { !$0.isRemoved }.compactMap(\.photo))
        guard !wanted.isEmpty else { return }
        Task.detached(priority: .utility) { Store.movePhotos(from: from, to: to, only: wanted) }
    }

    nonisolated static func movePhotos(from: URL, to: URL, only wanted: Set<String>) {
        let fm = FileManager.default
        guard let names = try? fm.contentsOfDirectory(atPath: from.path), names.contains(where: safePhotoName) else { return }
        do { try fm.createDirectory(at: to, withIntermediateDirectories: true) } catch { return }
        for name in names where safePhotoName(name) && wanted.contains(name) {
            let src = from.appendingPathComponent(name), dst = to.appendingPathComponent(name)
            let standIn = to.appendingPathComponent("." + name + ".icloud")
            var err: NSError?
            NSFileCoordinator().coordinate(writingItemAt: src, options: .forMoving, writingItemAt: dst, options: .forReplacing, error: &err) { s, d in
                guard !fm.fileExists(atPath: d.path), !fm.fileExists(atPath: standIn.path) else { return }
                try? fm.moveItem(at: s, to: d)
            }
        }
    }

    // Off the main thread, coordinated (another device's iCloud may be writing the same folder).

    nonisolated static func writePhoto(_ bytes: Data, named name: String, in folder: URL) -> Bool {
        guard safePhotoName(name), !bytes.isEmpty else { return false }
        let fm = FileManager.default
        do { try fm.createDirectory(at: folder, withIntermediateDirectories: true) } catch { return false }
        let url = folder.appendingPathComponent(name)
        var ok = false
        var err: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &err) { u in
            ok = (try? bytes.write(to: u, options: [.atomic, .completeFileProtectionUnlessOpen])) != nil
        }
        return ok && err == nil
    }

    /// The file is on this device in its newest version (or not in iCloud at all).
    nonisolated static func photoIsHere(_ url: URL) -> Bool {
        guard FileManager.default.fileExists(atPath: url.path) else { return false }
        let status = (try? url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]))?.ubiquitousItemDownloadingStatus
        return status == nil || status == .current
    }

    /// Nil when the file is not on this device yet (never waits for iCloud) or cannot be read.
    nonisolated static func readPhoto(at url: URL) -> Data? {
        guard photoIsHere(url) else { return nil }
        var out: Data?
        var err: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &err) { u in out = try? Data(contentsOf: u) }
        return err == nil ? out : nil
    }

    /// True when the file is gone afterwards (also when it was never there).
    nonisolated static func deletePhoto(at url: URL) -> Bool {
        let fm = FileManager.default
        var ok = false
        var err: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forDeleting, error: &err) { u in
            if fm.fileExists(atPath: u.path) { ok = (try? fm.removeItem(at: u)) != nil } else { ok = true }
        }
        // Not fetched to this device yet: iCloud shows a stand-in file; removing it removes the photo everywhere.
        let standIn = url.deletingLastPathComponent().appendingPathComponent("." + url.lastPathComponent + ".icloud")
        if fm.fileExists(atPath: standIn.path) { try? fm.removeItem(at: standIn) }
        return ok && err == nil
    }
}

struct Toast: Equatable, Identifiable {
    let id = UUID()
    let text: String
    let undo: (() -> Void)?
    static func == (a: Toast, b: Toast) -> Bool { a.id == b.id }
}

/// Tells the store when the shared file changes — written by another device through iCloud.
final class FileWatcher: NSObject, NSFilePresenter {
    let presentedItemURL: URL?
    let presentedItemOperationQueue = OperationQueue()
    private let changed: () -> Void
    private let query = NSMetadataQuery()
    /// True once iCloud has answered what exists in the app's folder. On a brand-new device the first answer is often
    /// an empty list given before iCloud has fetched its list: "no file" only counts 30 seconds after that answer.
    var cloudListIsKnown: Bool { gathered && (cloudHasFile || emptySince.map { Date().timeIntervalSince($0) > 30 } ?? false) }
    private var gathered = false
    /// When iCloud first answered with an empty list: the 30 seconds count from here.
    private var emptySince: Date?
    /// True when iCloud's list holds the file (whether or not it is on this device).
    private(set) var cloudHasFile = false

    init(url: URL, changed: @escaping () -> Void) {
        presentedItemURL = url
        self.changed = changed
        super.init()
        presentedItemOperationQueue.maxConcurrentOperationCount = 1
        NSFileCoordinator.addFilePresenter(self)
        if url.path.contains("Mobile Documents") {
            query.searchScopes = [NSMetadataQueryUbiquitousDataScope]
            query.predicate = NSPredicate(format: "%K == %@", NSMetadataItemFSNameKey, url.lastPathComponent)
            NotificationCenter.default.addObserver(self, selector: #selector(queryUpdated), name: .NSMetadataQueryDidUpdate, object: query)
            NotificationCenter.default.addObserver(self, selector: #selector(queryUpdated), name: .NSMetadataQueryDidFinishGathering, object: query)
            DispatchQueue.main.async { self.query.start() }
        }
    }
    deinit { NSFileCoordinator.removeFilePresenter(self); query.stop() }
    func presentedItemDidChange() { changed() }
    @objc private func queryUpdated() {
        gathered = true
        cloudHasFile = query.resultCount > 0
        if cloudHasFile { emptySince = nil } else if emptySince == nil { emptySince = Date() }
        if let url = presentedItemURL { try? FileManager.default.startDownloadingUbiquitousItem(at: url) }
        changed()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.changed() }
        // "No file" counts only after 30 seconds (see cloudListIsKnown): one more look then.
        if !cloudHasFile { DispatchQueue.main.asyncAfter(deadline: .now() + 31) { [weak self] in self?.changed() } }
    }
}
