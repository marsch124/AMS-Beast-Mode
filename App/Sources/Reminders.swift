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
    private static let startsPerList = 4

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

    /// Takes away everything that waits and plans it anew, so nothing is ever doubled or left over.
    func plan(lists: [BeastList], run: ActiveRun?) {
        guard !underTest else { return }
        let center = UNUserNotificationCenter.current()
        let now = Date()
        let c = Schedule.calendar()
        var planned: [(at: Date, request: UNNotificationRequest)] = []

        for list in lists where list.reminders && !list.isRemoved && list.startMinute != nil {
            let name = list.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "List" : list.name
            let n = list.tasks.count
            for start in Schedule.comingStarts(list, after: now, count: Self.startsPerList, c) {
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

        center.removeAllPendingNotificationRequests()
        // The running task comes first; then the soonest list reminders, up to the limit.
        var room = Self.most
        if let run, !run.isPaused, !run.isFinished, let end = run.stepEnd, end > now, let task = run.current {
            let content = self.content(title: "Time is up", body: "\(task.name) — tick it when it is done.", info: ["run": true])
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, end.timeIntervalSince(now)), repeats: false)
            center.add(UNNotificationRequest(identifier: "run-end", content: content, trigger: trigger))
            room -= 1
        }
        for item in planned.sorted(by: { $0.at < $1.at }).prefix(room) { center.add(item.request) }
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
        completionHandler([.banner, .list, .sound])
    }

    /// A tap on a reminder: tell the screens which list, or the running Beast Mode, to open.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let info = response.notification.request.content.userInfo
        let listID = (info["list"] as? String).flatMap { UUID(uuidString: $0) }
        let isRun = info["run"] as? Bool == true
        let isStart = info["start"] as? Bool == true
        DispatchQueue.main.async {
            if isRun { NotificationCenter.default.post(name: .beastOpenRun, object: nil) }
            else if let listID { NotificationCenter.default.post(name: isStart ? .beastStartList : .beastOpenList, object: listID) }
        }
        completionHandler()
    }
}
