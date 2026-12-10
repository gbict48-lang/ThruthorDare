import SwiftUI
import Observation

struct PlayerStats: Codable, Hashable {
    var truths = 0
    var dares = 0
    var hypes = 0
    var fails = 0
    var chickens = 0
}

enum Verdict { case fail, pass, hype }

struct ScoreEntry: Identifiable {
    let player: Player
    let score: Int
    var id: UUID { player.id }
}

/// Truth or Dare session. Picks players fairly, deals cards without repeats (also across
/// launches), resolves {partner} by attraction, scores with group verdicts, double-or-nothing,
/// passing the card on, streaks and Hot Seat rounds.
@MainActor
@Observable
final class GameEngine {
    enum Phase: Equatable {
        case choosing            // current player picks truth / dare
        case spinning            // bottle mode: bottle is spinning
        case card(DealtCard)     // a card is on screen
        case penalty(String)     // chickened out: penalty that can't be refused
        case hotSeat             // special round: everyone asks the current player
    }

    let players: [Player]
    let levels: [Level]
    let mode: GameMode
    @ObservationIgnored private let customCards: [Card]

    private(set) var phase: Phase = .choosing
    private(set) var current: Player
    private(set) var scores: [UUID: Int] = [:]
    private(set) var stats: [UUID: PlayerStats] = [:]
    private(set) var turnsTaken: [UUID: Int] = [:]
    private(set) var rerollsLeft: [UUID: Int] = [:]
    private(set) var truthStreak: [UUID: Int] = [:]
    private(set) var doubleUsed: Set<UUID> = []
    private(set) var doubleActive = false
    private(set) var cardsDealt = 0
    private(set) var round = 1
    @ObservationIgnored private var lastPlayerID: UUID?
    @ObservationIgnored private var used: Set<String> = []

    /// Gate checks injected by the UI (premium, free flirty taste).
    @ObservationIgnored var canUse: @MainActor (Level) -> Bool = { _ in true }
    @ObservationIgnored var onUse: @MainActor (Level) -> Void = { _ in }

    static let hotSeatEvery = 7
    static let passCost = 2

    init(players: [Player], levels: Set<Level>, mode: GameMode, customCards: [Card]) {
        self.players = players
        self.levels = Level.allCases.filter { levels.contains($0) }
        self.mode = mode
        self.customCards = customCards
        self.current = players.randomElement() ?? Player(name: "?", gender: .other, interestedIn: [], avatar: "🎲")
        for p in players {
            scores[p.id] = 0
            stats[p.id] = PlayerStats()
            turnsTaken[p.id] = 0
            rerollsLeft[p.id] = 1
            truthStreak[p.id] = 0
        }
        if mode == .bottle { phase = .spinning }
    }

    // MARK: State helpers

    /// Truth was picked twice in a row → dare is forced.
    var mustDare: Bool { (truthStreak[current.id] ?? 0) >= 2 }
    var canDouble: Bool { !doubleUsed.contains(current.id) }
    var canPass: Bool { players.count > 1 && score(of: current) >= Self.passCost }
    var currentRerolls: Int { rerollsLeft[current.id] ?? 0 }

    var leaderboard: [ScoreEntry] {
        players.map { ScoreEntry(player: $0, score: scores[$0.id] ?? 0) }.sorted { $0.score > $1.score }
    }

    func score(of p: Player) -> Int { scores[p.id] ?? 0 }
    func stat(of p: Player) -> PlayerStats { stats[p.id] ?? PlayerStats() }

    /// Fun end-of-game awards: (emoji, title key, player).
    var awards: [(emoji: String, key: String, player: Player)] {
        func best(_ value: (PlayerStats) -> Int) -> Player? {
            let ranked = players.map { ($0, value(stat(of: $0))) }.filter { $0.1 > 0 }.sorted { $0.1 > $1.1 }
            return ranked.first?.0
        }
        var out: [(String, String, Player)] = []
        if let p = best({ $0.dares }) { out.append(("😈", "award.daredevil", p)) }
        if let p = best({ $0.hypes }) { out.append(("🔥", "award.hype", p)) }
        if let p = best({ $0.truths }) { out.append(("😇", "award.honest", p)) }
        if let p = best({ $0.chickens }) { out.append(("🐔", "award.chicken", p)) }
        return out.map { (emoji: $0.0, key: $0.1, player: $0.2) }
    }

    // MARK: Turn flow

    func toggleDouble() {
        guard canDouble else { return }
        Haptics.tap()
        doubleActive.toggle()
    }

    /// Returns false when nothing could be dealt (e.g. level locked).
    @discardableResult
    func choose(_ kind: CardKind) -> Bool {
        let effective: CardKind = mustDare ? .dare : kind
        guard let dealt = deal(kind: effective, for: current) else { return false }
        if doubleActive { doubleUsed.insert(current.id) }
        if effective == .truth { truthStreak[current.id, default: 0] += 1 } else { truthStreak[current.id] = 0 }
        cardsDealt += 1
        Haptics.heavy()
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { phase = .card(dealt) }
        return true
    }

    @discardableResult
    func chooseRandom() -> Bool { choose(mustDare || Bool.random() ? .dare : .truth) }

    /// Free reroll: new card of the same kind, once per player per game.
    func reroll() {
        guard case .card(let dealt) = phase, currentRerolls > 0 else { return }
        if let next = deal(kind: dealt.card.kind, for: current) {
            rerollsLeft[current.id, default: 0] -= 1
            Haptics.tap()
            withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { phase = .card(next) }
        }
    }

    /// Swap who the partner is (always free).
    func swapPartner() {
        guard case .card(let dealt) = phase, dealt.partner != nil else { return }
        let others = partnerCandidates(for: current, level: dealt.card.level).filter { $0.id != dealt.partner?.id }
        guard let newPartner = others.randomElement() else { return }
        Haptics.tap()
        withAnimation {
            phase = .card(DealtCard(card: dealt.card, player: current, partner: newPartner,
                                    text: Self.resolve(dealt.card.text, partner: newPartner)))
        }
    }

    /// Pass the card to someone else for `passCost` points.
    func passCard() {
        guard case .card(let dealt) = phase, canPass else { return }
        let target = players.filter { $0.id != current.id }.randomElement()!
        scores[current.id, default: 0] -= Self.passCost
        var partner = dealt.partner
        if partner?.id == target.id || partner == nil && dealt.card.needsPartner {
            partner = partnerCandidates(for: target, level: dealt.card.level).randomElement()
        }
        current = target
        Haptics.heavy()
        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
            phase = .card(DealtCard(card: dealt.card, player: target, partner: partner,
                                    text: Self.resolve(dealt.card.text, partner: partner)))
        }
    }

    /// Group verdict after a card.
    func verdict(_ v: Verdict) {
        guard case .card(let dealt) = phase else { return }
        var points = dealt.card.kind == .dare ? 2 : 1
        if dealt.card.level == .spicy || dealt.card.level == .extreme { points += 1 }
        var s = stats[current.id] ?? PlayerStats()
        switch v {
        case .fail:
            points = -1
            s.fails += 1
        case .pass:
            break
        case .hype:
            points += 2
            s.hypes += 1
        }
        if v != .fail {
            if dealt.card.kind == .dare { s.dares += 1 } else { s.truths += 1 }
        }
        if doubleActive { points *= 2 }
        doubleActive = false
        stats[current.id] = s
        scores[current.id, default: 0] += points
        v == .fail ? Haptics.warning() : Haptics.success()
        nextTurn()
    }

    func chickenOut() {
        let penalty = ContentStore.shared.penalties.randomElement()?.text ?? L("penalty.fallback")
        scores[current.id, default: 0] -= doubleActive ? 4 : 2
        doubleActive = false
        stats[current.id, default: PlayerStats()].chickens += 1
        Haptics.warning()
        withAnimation(.spring) { phase = .penalty(penalty) }
    }

    func finishPenalty() { nextTurn() }
    func finishHotSeat() {
        scores[current.id, default: 0] += 2
        nextTurn()
    }

    func bottleLanded(on player: Player) {
        current = player
        withAnimation(.spring) { phase = .choosing }
    }

    private func nextTurn() {
        turnsTaken[current.id, default: 0] += 1
        lastPlayerID = current.id
        round += 1
        if mode == .bottle {
            withAnimation(.spring) { phase = .spinning }
            return
        }
        current = pickNextPlayer()
        if round % Self.hotSeatEvery == 0 && players.count >= 3 {
            withAnimation(.spring) { phase = .hotSeat }
        } else {
            withAnimation(.spring) { phase = .choosing }
        }
    }

    /// Balanced picker: never twice in a row, players who are behind on turns go first.
    func pickNextPlayer() -> Player {
        let pool = players.count > 1 ? players.filter { $0.id != lastPlayerID } : players
        let minTurns = pool.map { turnsTaken[$0.id] ?? 0 }.min() ?? 0
        let behind = pool.filter { (turnsTaken[$0.id] ?? 0) == minTurns }
        return behind.randomElement() ?? pool.randomElement() ?? current
    }

    func bottleTarget() -> Player { pickNextPlayer() }

    // MARK: Dealing

    private func deal(kind: CardKind, for player: Player) -> DealtCard? {
        let allowed = levels.filter { canUse($0) }
        guard !allowed.isEmpty else { return nil }

        let all = (ContentStore.shared.cards + customCards).filter { allowed.contains($0.level) && $0.kind == kind }
        let fits: (Card) -> Bool = { !$0.needsPartner || !self.partnerCandidates(for: player, level: $0.level).isEmpty }

        // Unseen this game and in earlier games first.
        var pool = all.filter { !used.contains($0.id) && !SeenCards.contains($0.id) && fits($0) }
        if pool.isEmpty {
            SeenCards.reset(all.map(\.id))
            pool = all.filter { !used.contains($0.id) && fits($0) }
        }
        if pool.isEmpty {
            used.subtract(all.map(\.id))
            pool = all.filter(fits)
        }

        // Fair mix between the selected levels: pick a level first, then a card.
        let levelsInPool = Array(Set(pool.map(\.level)))
        guard let level = levelsInPool.randomElement(),
              let card = pool.filter({ $0.level == level }).randomElement() else { return nil }

        used.insert(card.id)
        SeenCards.insert(card.id)
        onUse(card.level)

        let partner = card.needsPartner ? partnerCandidates(for: player, level: card.level).randomElement() : nil
        return DealtCard(card: card, player: player, partner: partner, text: Self.resolve(card.text, partner: partner))
    }

    /// Flirty+ levels: mutual matches first, then people the player is into. Lower levels: anyone else.
    func partnerCandidates(for player: Player, level: Level) -> [Player] {
        let others = players.filter { $0.id != player.id }
        guard level.usesAttraction else { return others }
        let mutual = others.filter { player.isMutualMatch(with: $0) }
        if !mutual.isEmpty { return mutual }
        return others.filter { player.isInto($0) }
    }

    static func resolve(_ text: String, partner: Player?) -> String {
        let name = partner?.name ?? L("game.someone")
        var text = text
        // French elision: "de Emma" → "d'Emma", "que Alex" → "qu'Alex".
        if ContentStore.contentLanguage() == "fr",
           let first = name.lowercased().first, "aeiouyhàâéèêëîïôûü".contains(first) {
            for (full, short) in [("de {partner}", "d'{partner}"), ("De {partner}", "D'{partner}"),
                                  ("que {partner}", "qu'{partner}"), ("Que {partner}", "Qu'{partner}")] {
                text = text.replacingOccurrences(of: full, with: short)
            }
        }
        return text.replacingOccurrences(of: "{partner}", with: name)
    }
}

/// Never Have I Ever / Most Likely To session.
@MainActor
@Observable
final class PartyEngine {
    let kind: GameKind
    let players: [Player]
    let levels: [Level]

    private(set) var card: Card?
    private(set) var cardText = ""
    /// NHIE: fingers down (5 = out). MLT: times picked.
    private(set) var marks: [UUID: Int] = [:]
    private(set) var selected: Set<UUID> = []
    private(set) var round = 0
    private(set) var lastPenalty: (player: Player, text: String)?
    @ObservationIgnored private var used: Set<String> = []

    @ObservationIgnored var canUse: @MainActor (Level) -> Bool = { _ in true }
    @ObservationIgnored var onUse: @MainActor (Level) -> Void = { _ in }

    static let lives = 5

    init(kind: GameKind, players: [Player], levels: Set<Level>) {
        self.kind = kind
        self.players = players
        self.levels = Level.allCases.filter { levels.contains($0) }
        for p in players { marks[p.id] = 0 }
    }

    var cardKind: CardKind { kind == .neverHaveIEver ? .never : .likely }

    func livesLeft(_ p: Player) -> Int { max(0, Self.lives - (marks[p.id] ?? 0)) }

    var leaderboard: [ScoreEntry] {
        // Fewer marks = better.
        players.map { ScoreEntry(player: $0, score: marks[$0.id] ?? 0) }.sorted { $0.score < $1.score }
    }

    /// Draws the next card. Returns false when no allowed level has cards (paywall).
    @discardableResult
    func next() -> Bool {
        let allowed = levels.filter { canUse($0) }
        let all = ContentStore.shared.cards.filter { allowed.contains($0.level) && $0.kind == cardKind }
        guard !all.isEmpty else { return false }
        var pool = all.filter { !used.contains($0.id) && !SeenCards.contains($0.id) }
        if pool.isEmpty { SeenCards.reset(all.map(\.id)); pool = all.filter { !used.contains($0.id) } }
        if pool.isEmpty { used.removeAll(); pool = all }
        guard let c = pool.randomElement() else { return false }
        used.insert(c.id)
        SeenCards.insert(c.id)
        onUse(c.level)
        selected = []
        lastPenalty = nil
        round += 1
        Haptics.heavy()
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
            card = c
            cardText = GameEngine.resolve(c.text, partner: players.randomElement())
        }
        return true
    }

    /// NHIE: toggle "I have". MLT: pick the one most pointed at (single).
    func toggle(_ p: Player) {
        Haptics.tap()
        if kind == .mostLikely {
            selected = selected.contains(p.id) ? [] : [p.id]
        } else if selected.contains(p.id) {
            selected.remove(p.id)
        } else {
            selected.insert(p.id)
        }
    }

    /// Commit this round: marks for the selected players; MLT winner gets a penalty.
    func commit() {
        for id in selected { marks[id, default: 0] += 1 }
        if kind == .mostLikely, let id = selected.first, let p = players.first(where: { $0.id == id }) {
            let pen = ContentStore.shared.penalties.randomElement()?.text ?? L("penalty.fallback")
            lastPenalty = (p, pen)
        }
        Haptics.success()
    }
}
