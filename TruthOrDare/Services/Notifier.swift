import UserNotifications
import Foundation

/// On-device usage memory (never leaves the phone) used to personalise notifications.
enum Usage {
    private static var d: UserDefaults { .standard }

    static func gameStarted(kind: GameKind, levels: [Level], players: [Player]) {
        d.set(Date(), forKey: "u.lastPlayed")
        d.set(kind.rawValue, forKey: "u.lastKind")
        d.set(true, forKey: "u.unfinished")
        d.set(players.map(\.name), forKey: "u.lastNames")
        var counts = d.dictionary(forKey: "u.levelCounts") as? [String: Int] ?? [:]
        for l in levels { counts[l.rawValue, default: 0] += 1 }
        d.set(counts, forKey: "u.levelCounts")
        var hours = d.array(forKey: "u.hours") as? [Int] ?? []
        hours.append(Calendar.current.component(.hour, from: Date()))
        d.set(Array(hours.suffix(12)), forKey: "u.hours")
        // Weekend streak: count consecutive weeks with at least one game.
        let week = Calendar.current.component(.weekOfYear, from: Date()) + 100 * Calendar.current.component(.yearForWeekOfYear, from: Date())
        let lastWeek = d.integer(forKey: "u.lastWeek")
        if week != lastWeek {
            let consecutive = lastWeek != 0 && (week - lastWeek == 1 || (week % 100 == 1 && lastWeek / 100 == week / 100 - 1))
            d.set(consecutive ? d.integer(forKey: "u.weekStreak") + 1 : 1, forKey: "u.weekStreak")
            d.set(week, forKey: "u.lastWeek")
        }
    }

    static func gameFinished() { d.set(false, forKey: "u.unfinished") }

    static var hasUnfinishedGame: Bool { d.bool(forKey: "u.unfinished") }
    static var weekStreak: Int { d.integer(forKey: "u.weekStreak") }
    static var lastNames: [String] { d.stringArray(forKey: "u.lastNames") ?? [] }

    static var favoriteLevel: Level? {
        let counts = d.dictionary(forKey: "u.levelCounts") as? [String: Int] ?? [:]
        return counts.max { $0.value < $1.value }.flatMap { Level(rawValue: $0.key) }
    }

    /// The hour they usually start playing (evening hours only), if known.
    static var usualHour: Int? {
        let hours = (d.array(forKey: "u.hours") as? [Int] ?? []).filter { $0 >= 17 && $0 <= 23 }
        guard hours.count >= 2 else { return nil }
        let freq = Dictionary(grouping: hours, by: { $0 }).mapValues(\.count)
        return freq.max { $0.value < $1.value }?.key
    }
}

/// Local notifications. Timed around when people actually party, personalised with on-device usage.
enum Notifier {
    private static var center: UNUserNotificationCenter { .current() }

    /// In-app switch (Settings). When off, nothing gets scheduled even if iOS allows it.
    static var enabled: Bool {
        get { UserDefaults.standard.object(forKey: "notifEnabled") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "notifEnabled") }
    }

    static func requestPermission() async -> Bool {
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        if granted {
            scheduleWeekly()
            scheduleSpicyTeaser(isPremium: UserDefaults.standard.bool(forKey: "premiumCache"))
        }
        return granted
    }

    static func isAuthorized() async -> Bool {
        let settings = await center.notificationSettings()
        return settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
    }

    /// Fri / Sat / Sun evening nudges. Text rotates every time the app opens.
    /// Uses the hour they usually start playing when we know it.
    static func scheduleWeekly() {
        let usual = Usage.usualHour
        let slots: [(id: String, weekday: Int, hour: Int, minute: Int, pool: String)] = [
            ("weekly.fri", 6, usual ?? 20, 0, "fri"),
            ("weekly.sat", 7, usual ?? 21, 0, "sat"),
            ("weekly.sun", 1, 19, 0, "sun"),
        ]
        center.removePendingNotificationRequests(withIdentifiers: slots.map { $0.id } + ["weekly.wed"])
        for s in slots {
            var date = DateComponents()
            date.weekday = s.weekday
            date.hour = max(0, s.hour - (usual == nil ? 0 : 1)) // an hour before their usual start
            date.minute = s.minute
            let n = Int.random(in: 1...4)
            add(id: s.id, title: L("notif.\(s.pool).\(n).title"), body: L("notif.\(s.pool).\(n).body"),
                trigger: UNCalendarNotificationTrigger(dateMatching: date, repeats: true))
        }
        scheduleStreak()
    }

    /// Saturday 18:00: protect the weekend streak (loss aversion).
    private static func scheduleStreak() {
        let id = "streak"
        center.removePendingNotificationRequests(withIdentifiers: [id])
        let streak = Usage.weekStreak
        guard streak >= 2 else { return }
        var date = DateComponents()
        date.weekday = 7
        date.hour = 18
        add(id: id, title: LF("notif.streak.title", streak), body: L("notif.streak.body"),
            trigger: UNCalendarNotificationTrigger(dateMatching: date, repeats: false))
    }

    /// After every finished game: comeback in 3 days (personal: the loser "owes" a dare)
    /// + unseen cards in their favourite level 5 days later.
    static func scheduleAfterGame(players: [Player], loserName: String?) {
        center.removePendingNotificationRequests(withIdentifiers: ["comeback", "unseen", "unfinished"])
        let body: String
        if let loser = loserName {
            body = LF("notif.comeback.loser", loser)
        } else if let name = players.randomElement()?.name {
            body = LF("notif.comeback.name", name)
        } else {
            body = L("notif.comeback.generic")
        }
        add(id: "comeback", title: L("notif.comeback.title"), body: body, trigger: at(daysFromNow: 3, hour: Usage.usualHour ?? 20))

        if let level = Usage.favoriteLevel {
            let unseen = ContentStore.shared.cards.filter { $0.level == level && !SeenCards.contains($0.id) }.count
            if unseen > 20 {
                add(id: "unseen", title: LF("notif.unseen.title", level.emoji, level.title),
                    body: LF("notif.unseen.body", unseen), trigger: at(daysFromNow: 5, hour: 19))
            }
        }
    }

    /// Quit a game halfway: remind them the next evening.
    static func scheduleUnfinished(leader: String?) {
        let id = "unfinished"
        center.removePendingNotificationRequests(withIdentifiers: [id])
        let body = leader.map { LF("notif.unfinished.leader", $0) } ?? L("notif.unfinished.body")
        add(id: id, title: L("notif.unfinished.title"), body: body, trigger: at(daysFromNow: 1, hour: Usage.usualHour ?? 20))
    }

    /// Free Flirty cards are back tomorrow evening.
    static func scheduleFlirtyRefill() {
        let id = "flirty.refill"
        center.removePendingNotificationRequests(withIdentifiers: [id])
        add(id: id, title: L("notif.flirty.title"), body: L("notif.flirty.body"), trigger: at(daysFromNow: 1, hour: 20))
    }

    /// Looked at Premium but didn't buy: one gentle, honest reminder (max once a week).
    static func schedulePaywallFollowUp(isPremium: Bool) {
        let id = "paywall.followup"
        let key = "lastPaywallFollowUp"
        guard !isPremium else { center.removePendingNotificationRequests(withIdentifiers: [id]); return }
        if let last = UserDefaults.standard.object(forKey: key) as? Date, Date().timeIntervalSince(last) < 7 * 86400 { return }
        UserDefaults.standard.set(Date(), forKey: key)
        add(id: id, title: L("notif.paywall.title"), body: L("notif.paywall.body"),
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 22 * 3600, repeats: false))
    }

    /// For free users: tease the locked Spicy level once, 2 days after install.
    static func scheduleSpicyTeaser(isPremium: Bool) {
        let id = "teaser.spicy"
        if isPremium { center.removePendingNotificationRequests(withIdentifiers: [id]); return }
        guard !UserDefaults.standard.bool(forKey: "teaserScheduled") else { return }
        UserDefaults.standard.set(true, forKey: "teaserScheduled")
        add(id: id, title: L("notif.teaser.title"), body: L("notif.teaser.body"), trigger: at(daysFromNow: 2, hour: 20))
    }

    /// One day before the trial turns into a paid subscription.
    static func scheduleTrialReminder(endDate: Date?) {
        let id = "trial.reminder"
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard let end = endDate else { return }
        let fire = end.addingTimeInterval(-24 * 3600)
        guard fire > Date() else { return }
        add(id: id, title: L("notif.trial.title"), body: L("notif.trial.body"),
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: fire.timeIntervalSinceNow, repeats: false))
    }

    static func cancelAll() { center.removeAllPendingNotificationRequests() }

    // MARK: Helpers

    private static func at(daysFromNow days: Int, hour: Int) -> UNNotificationTrigger {
        let cal = Calendar.current
        let day = cal.date(byAdding: .day, value: days, to: Date()) ?? Date()
        var comps = cal.dateComponents([.year, .month, .day], from: day)
        comps.hour = hour
        comps.minute = 0
        return UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
    }

    private static func add(id: String, title: String, body: String, trigger: UNNotificationTrigger) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        guard enabled else { return }
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
