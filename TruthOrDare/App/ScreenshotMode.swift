#if DEBUG
import SwiftUI

/// App Store screenshot mode (Debug builds only). CI launches the app with
/// `-uiShot N` and captures the simulator screen. Demo texts are tame on purpose:
/// App Store metadata (screenshots included) must suit all audiences.
enum ScreenshotMode {
    static var shot: Int? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-uiShot"), i + 1 < args.count else { return nil }
        return Int(args[i + 1])
    }

    /// Plan to pre-select on the paywall shot: weekly, yearly or lifetime.
    static var plan: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-uiPlan"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    static let players: [Player] = [
        Player(name: "Emma", gender: .woman, interestedIn: [.man], avatar: "💋"),
        Player(name: "Liam", gender: .man, interestedIn: [.woman], avatar: "😎"),
        Player(name: "Sofia", gender: .woman, interestedIn: [.man], avatar: "🦊"),
        Player(name: "Noah", gender: .man, interestedIn: [.woman], avatar: "🔥"),
    ]

    @MainActor static func prepare(_ app: AppState) {
        app.hasOnboarded = true
        app.notificationsAsked = true
        app.isAdultConfirmed = true
        app.players = players
        app.selectedLevels = [.party, .flirty, .spicy]
        app.gameLength = .normal
    }

    private static var dutch: Bool { (Locale.preferredLanguages.first ?? "").hasPrefix("nl") }

    static var dareText: String {
        dutch ? "Fluister iets in het oor van {partner} wat je nog nooit aan iemand hebt verteld."
              : "Whisper something into {partner}'s ear that you've never told anyone."
    }

    static var truthText: String {
        dutch ? "Wie in deze kamer zou je je diepste geheim toevertrouwen, en wie absoluut niet?"
              : "Who in this room would you trust with your deepest secret, and who definitely not?"
    }

    @MainActor static func game(_ kind: CardKind) -> GameEngine {
        let e = GameEngine(players: players, levels: [.party, .flirty], mode: .turns, customCards: [], maxRounds: 20)
        let card = kind == .dare
            ? Card(id: "demo.d", level: .flirty, kind: .dare, text: dareText)
            : Card(id: "demo.t", level: .party, kind: .truth, text: truthText)
        e.demoShow(card, player: kind == .dare ? players[0] : players[2],
                   partner: kind == .dare ? players[1] : nil, lucky: kind == .dare)
        return e
    }

    @MainActor static func party() -> PartyEngine {
        let e = PartyEngine(kind: .neverHaveIEver, players: players, levels: [.party], maxRounds: 20)
        _ = e.next()
        e.toggle(players[1])
        e.toggle(players[3])
        return e
    }
}

struct ScreenshotRoot: View {
    let shot: Int

    var body: some View {
        switch shot {
        case 2:
            NavigationStack { SetupView(kind: .truthOrDare) }
        case 3:
            GameView(engine: ScreenshotMode.game(.dare))
        case 4:
            GameView(engine: ScreenshotMode.game(.truth))
        case 5:
            PartyGameView(engine: ScreenshotMode.party())
        case 7:
            PaywallView(source: .home)
        case 6:
            let p = ScreenshotMode.players
            ResultsView(entries: [ScoreEntry(player: p[0], score: 24), ScoreEntry(player: p[1], score: 19),
                                  ScoreEntry(player: p[2], score: 15), ScoreEntry(player: p[3], score: 9)],
                        unit: L("unit.points"),
                        awards: [(emoji: "😈", key: "award.daredevil", player: p[0]),
                                 (emoji: "🔥", key: "award.hype", player: p[1]),
                                 (emoji: "😇", key: "award.honest", player: p[2])],
                        players: p, close: {})
        default:
            HomeView()
        }
    }
}
#endif
