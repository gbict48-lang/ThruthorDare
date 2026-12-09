import UserNotifications
import Foundation

/// Local notifications, timed around when people actually party.
///  - Fri 20:00 / Sat 21:00 / Wed 19:30 weekly party nudges
///  - "Comeback" 3 days after the last game, personalised with player names
///  - Spicy teaser for free users 2 days after their first game
///  - Honest trial reminder 1 day before a free trial converts
enum Notifier {
    private static var center: UNUserNotificationCenter { .current() }

    static func requestPermission() async -> Bool {
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        if granted { scheduleWeekly() }
        return granted
    }

    static func isAuthorized() async -> Bool {
        let settings = await center.notificationSettings()
        return settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
    }

    static func scheduleWeekly() {
        let slots: [(id: String, weekday: Int, hour: Int, minute: Int, title: String, body: String)] = [
            ("weekly.fri", 6, 20, 0, L("notif.fri.title"), L("notif.fri.body")),
            ("weekly.sat", 7, 21, 0, L("notif.sat.title"), L("notif.sat.body")),
            ("weekly.wed", 4, 19, 30, L("notif.wed.title"), L("notif.wed.body")),
        ]
        center.removePendingNotificationRequests(withIdentifiers: slots.map { $0.id })
        for s in slots {
            var date = DateComponents()
            date.weekday = s.weekday
            date.hour = s.hour
            date.minute = s.minute
            let trigger = UNCalendarNotificationTrigger(dateMatching: date, repeats: true)
            add(id: s.id, title: s.title, body: s.body, trigger: trigger)
        }
    }

    /// Call after every finished game. Uses the group's names: personal = higher open rate.
    static func scheduleComeback(players: [Player], loserName: String?) {
        center.removePendingNotificationRequests(withIdentifiers: ["comeback"])
        let body: String
        if let loser = loserName {
            body = LF("notif.comeback.loser", loser)
        } else if let name = players.randomElement()?.name {
            body = LF("notif.comeback.name", name)
        } else {
            body = L("notif.comeback.generic")
        }
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3 * 24 * 3600, repeats: false)
        add(id: "comeback", title: L("notif.comeback.title"), body: body, trigger: trigger)
    }

    /// For free users: tease the locked Spicy level.
    static func scheduleSpicyTeaser(isPremium: Bool) {
        let id = "teaser.spicy"
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard !isPremium, !UserDefaults.standard.bool(forKey: "teaserScheduled") else { return }
        UserDefaults.standard.set(true, forKey: "teaserScheduled")
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 2 * 24 * 3600, repeats: false)
        add(id: id, title: L("notif.teaser.title"), body: L("notif.teaser.body"), trigger: trigger)
    }

    /// One day before the trial turns into a paid subscription.
    static func scheduleTrialReminder(endDate: Date?) {
        let id = "trial.reminder"
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard let end = endDate else { return }
        let fire = end.addingTimeInterval(-24 * 3600)
        guard fire > Date() else { return }
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: fire.timeIntervalSinceNow, repeats: false)
        add(id: id, title: L("notif.trial.title"), body: L("notif.trial.body"), trigger: trigger)
    }

    static func cancelAll() {
        center.removeAllPendingNotificationRequests()
    }

    private static func add(id: String, title: String, body: String, trigger: UNNotificationTrigger) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
