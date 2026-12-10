import SwiftUI
import Observation

/// Persistent app-wide state: players, preferences, onboarding, counters.
@MainActor
@Observable
final class AppState {
    var players: [Player] { didSet { Persist.save(players, key: "players") } }
    var selectedLevels: Set<Level> { didSet { Persist.save(Array(selectedLevels), key: "levels") } }
    var mode: GameMode { didSet { UserDefaults.standard.set(mode.rawValue, forKey: "mode") } }
    var customCards: [Card] { didSet { Persist.save(customCards, key: "customCards") } }

    var hasOnboarded: Bool { didSet { UserDefaults.standard.set(hasOnboarded, forKey: "onboarded") } }
    var isAdultConfirmed: Bool { didSet { UserDefaults.standard.set(isAdultConfirmed, forKey: "adult") } }
    var dareTimerEnabled: Bool { didSet { UserDefaults.standard.set(dareTimerEnabled, forKey: "dareTimer") } }
    var notificationsAsked: Bool { didSet { UserDefaults.standard.set(notificationsAsked, forKey: "notifAsked") } }
    var gamesFinished: Int { didSet { UserDefaults.standard.set(gamesFinished, forKey: "gamesFinished") } }
    var gameLength: GameLength { didSet { UserDefaults.standard.set(gameLength.rawValue, forKey: "gameLength") } }
    /// Bumped when the free Flirty counter changes so views refresh.
    private(set) var flirtyTick = 0

    // Paywall presentation (global so any screen can trigger it).
    var paywallSource: PaywallSource?
    /// Paywall to open once the Settings sheet is fully dismissed.
    var pendingPaywall: PaywallSource?

    init() {
        let d = UserDefaults.standard
        players = Persist.load([Player].self, key: "players") ?? []
        let levels = Persist.load([Level].self, key: "levels") ?? [.chill, .party]
        selectedLevels = Set(levels.isEmpty ? [.chill] : levels)
        mode = GameMode(rawValue: d.string(forKey: "mode") ?? "") ?? .turns
        customCards = Persist.load([Card].self, key: "customCards") ?? []
        hasOnboarded = d.bool(forKey: "onboarded")
        isAdultConfirmed = d.bool(forKey: "adult")
        dareTimerEnabled = d.object(forKey: "dareTimer") as? Bool ?? true
        notificationsAsked = d.bool(forKey: "notifAsked")
        gamesFinished = d.integer(forKey: "gamesFinished")
        gameLength = GameLength(rawValue: d.object(forKey: "gameLength") as? Int ?? 20) ?? .normal
    }

    // MARK: Free Flirty taste (resets daily)

    var flirtyFreeLeftToday: Int {
        _ = flirtyTick
        let d = UserDefaults.standard
        let today = Self.dayStamp()
        if d.string(forKey: "flirtyDay") != today { return AppConfig.freeFlirtyCardsPerDay }
        return max(0, AppConfig.freeFlirtyCardsPerDay - d.integer(forKey: "flirtyUsed"))
    }

    func consumeFlirtyFree() {
        let d = UserDefaults.standard
        let today = Self.dayStamp()
        if d.string(forKey: "flirtyDay") != today {
            d.set(today, forKey: "flirtyDay")
            d.set(0, forKey: "flirtyUsed")
        }
        d.set(d.integer(forKey: "flirtyUsed") + 1, forKey: "flirtyUsed")
        flirtyTick += 1
        if flirtyFreeLeftToday == 0 { Notifier.scheduleFlirtyRefill() }
    }

    private static func dayStamp() -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }

    func showPaywall(_ source: PaywallSource) {
        Haptics.tap()
        paywallSource = source
    }
}

enum PaywallSource: String, Identifiable {
    case onboarding, lockedLevel, heatingUp, flirtyLimit, customCards, settings, home
    var id: String { rawValue }
}
