import Foundation
import UserNotifications
import BeastCore

extension Notification.Name {
    /// A list's reminder was tapped; `object` is the list's UUID.
    static let beastOpenList = Notification.Name("beastOpenList")
    /// A tap on the reminder at start time: that list starts at once.
    static let beastStartList = Notification.Name("beastStartList")
    /// The "Time is up" reminder of the running Beast Mode was tapped.
    static let beastOpenRun = Notification.Name("beastOpenRun")
}

/// The app's own reminders: 10 minutes before a list starts, at its start, and when a running task's time is up.
@MainActor
final class Reminders: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Reminders()
    private var underTest: Bool { ProcessInfo.processInfo.arguments.contains("-uiTesting") }
    /// iOS keeps at most 64 waiting; stay well under it.
    private static let most = 60
    /// The fewer lists remind, the further ahead each is planned (1 list: 30 starts, 7 lists: 4 each).
    private static func startsPerList(_ lists: Int) -> Int { max(4, most / (2 * max(1, lists))) }
    /// A reminder tapped while the app was closed waits here until the first screen is up.
    private var waiting: (name: Notification.Name, object: UUID?)?
    private var screenReady = false

    /// The first screen is up: hand over the tap that opened the app, if there was one.
    func screenIsReady() {
        screenReady = true
        guard let w = waiting else { return }
        waiting = nil
        DispatchQueue.main.async { NotificationCenter.default.post(name: w.name, object: w.object) }
    }
    private func tell(_ name: Notification.Name, _ object: UUID?) {
        if screenReady { NotificationCenter.default.post(name: name, object: object) } else { waiting = (name, object) }
    }

    /// Call at launch, so taps on reminders reach the app.
    func start() {
        guard !underTest else { return }
        UNUserNotificationCenter.current().delegate = self
    }

    /// Asks the owner for banners and sound (no badge). True when allowed.
    func ask() async -> Bool {
        guard !underTest else { return false }
        return (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// Plans everything anew, so nothing is ever doubled or left over.
    /// `listsKnown`: false while the lists have not been read yet; then the reminders of the lists stay as they are.
    func plan(lists: [BeastList], listsKnown: Bool = true, run: ActiveRun?, done: (@MainActor (String?) -> Void)? = nil) {
        guard !underTest else { return }
        let now = Date()
        let c = Schedule.calendar()
        var planned: [(at: Date, request: UNNotificationRequest)] = []

        let reminding = lists.filter { $0.reminders && !$0.isRemoved && !$0.isArchived && $0.startMinute != nil }
        let starts = Self.startsPerList(reminding.count)
        for list in reminding {
            let name = list.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "List" : list.name
            let n = list.tasks.count
            for start in Schedule.comingStarts(list, after: now, count: starts, c) {
                let stamp = Int(start.timeIntervalSince1970)
                let before = start.addingTimeInterval(-600)
                if before > now {
                    planned.append((before, request("list-\(list.id.uuidString)-\(stamp)-before", at: before, c,
                                                    title: "\(name) in 10 minutes",
                                                    body: "\(n) task" + (n == 1 ? "" : "s") + " · \(list.totalMinutes) min",
                                                    info: ["list": list.id.uuidString])))
                }
                planned.append((start, request("list-\(list.id.uuidString)-\(stamp)-start", at: start, c,
                                               title: "Beast Mode: \(name)", body: "Tap to start.",
                                               info: ["list": list.id.uuidString, "start": true])))
            }
        }

        var wanted: [UNNotificationRequest] = []
        // The running task comes first; then the soonest list reminders, up to the limit.
        var room = Self.most
        if let run, !run.isPaused, !run.isFinished, let end = run.stepEnd, end > now, let task = run.current {
            let content = self.content(title: "Time is up", body: "\(task.name) — tick it when it is done.", info: ["run": true])
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, end.timeIntervalSince(now)), repeats: false)
            wanted.append(UNNotificationRequest(identifier: "run-end", content: content, trigger: trigger))
            room -= 1
        }
        for item in planned.sorted(by: { $0.at < $1.at }).prefix(room) { wanted.append(item.request) }
        NoticeQueue.replace(wanted, mine: { listsKnown || !$0.hasPrefix("list-") }, done: done)
    }

    // MARK: The parts

    private func content(title: String, body: String, info: [String: Any]) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        content.userInfo = info
        return content
    }

    private func request(_ id: String, at: Date, _ c: Calendar, title: String, body: String, info: [String: Any]) -> UNNotificationRequest {
        var parts = c.dateComponents([.year, .month, .day, .hour, .minute, .second], from: at)
        parts.calendar = c
        parts.timeZone = c.timeZone
        return UNNotificationRequest(identifier: id, content: content(title: title, body: body, info: info),
                                     trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
    }

    // MARK: What the system tells us (it may call from any thread)

    /// A reminder arriving while the app is in front still shows, with sound.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        DispatchQueue.main.async { completionHandler([.banner, .list, .sound]) }
    }

    /// A tap on a reminder: tell the screens which list, or the running Beast Mode, to open.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let info = response.notification.request.content.userInfo
        let listID = (info["list"] as? String).flatMap { UUID(uuidString: $0) }
        let isRun = info["run"] as? Bool == true
        let isStart = info["start"] as? Bool == true
        DispatchQueue.main.async {
            if isRun { self.tell(.beastOpenRun, nil) }
            else if let listID { self.tell(isStart ? .beastStartList : .beastOpenList, listID) }
            completionHandler()
        }
    }
}
