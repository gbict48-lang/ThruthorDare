import SwiftUI
import Observation

/// One game session. Picks players fairly, deals cards without repeats,
/// resolves {partner} by attraction, tracks scores, streaks and special rounds.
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
    private let customCards: [Card]

    private(set) var phase: Phase = .choosing
    private(set) var current: Player
    private(set) var scores: [UUID: Int] = [:]
    private(set) var turnsTaken: [UUID: Int] = [:]
    private(set) var rerollsLeft: [UUID: Int] = [:]
    private(set) var truthStreak: [UUID: Int] = [:]
    private(set) var cardsDealt = 0
    private(set) var round = 1
    @ObservationIgnored private var lastPlayerID: UUID?
    @ObservationIgnored private var used: Set<String> = []

    /// Gate checks injected by the UI (premium, free flirty taste).
    @ObservationIgnored var canUse: @MainActor (Level) -> Bool = { _ in true }
    @ObservationIgnored var onUse: @MainActor (Level) -> Void = { _ in }

    static let hotSeatEvery = 7

    init(players: [Player], levels: Set<Level>, mode: GameMode, customCards: [Card]) {
        self.players = players
        self.levels = Level.allCases.filter { levels.contains($0) }
        self.mode = mode
        self.customCards = customCards
        self.current = players.randomElement() ?? Player(name: "?", gender: .other, interestedIn: [], avatar: "🎲")
        for p in players {
            scores[p.id] = 0
            turnsTaken[p.id] = 0
            rerollsLeft[p.id] = 1
            truthStreak[p.id] = 0
        }
        if mode == .bottle { phase = .spinning }
    }

    // MARK: Turn flow

    /// Truth was picked twice in a row → dare is forced.
    var mustDare: Bool { (truthStreak[current.id] ?? 0) >= 2 }

    var leaderboard: [(player: Player, score: Int)] {
        players.map { (player: $0, score: scores[$0.id] ?? 0) }.sorted { $0.score > $1.score }
    }

    func score(of p: Player) -> Int { scores[p.id] ?? 0 }
    var currentRerolls: Int { rerollsLeft[current.id] ?? 0 }

    /// Returns false when nothing could be dealt (e.g. level locked).
    @discardableResult
    func choose(_ kind: CardKind) -> Bool {
        let effective: CardKind = mustDare ? .dare : kind
        guard let dealt = deal(kind: effective, for: current) else { return false }
        if effective == .truth { truthStreak[current.id, default: 0] += 1 } else { truthStreak[current.id] = 0 }
        cardsDealt += 1
        Haptics.heavy()
        withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) { phase = .card(dealt) }
        return true
    }

    /// Random truth or dare (respects the forced dare).
    @discardableResult
    func chooseRandom() -> Bool { choose(mustDare || Bool.random() ? .dare : .truth) }

    /// Free reroll: new card of the same kind, once per player per game.
    func reroll() {
        guard case .card(let dealt) = phase, currentRerolls > 0 else { return }
        if let next = deal(kind: dealt.card.kind, for: current) {
            rerollsLeft[current.id, default: 0] -= 1
            Haptics.tap()
            withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { phase = .card(next) }
        }
    }

    /// Swap who the partner is (consent first: always free).
    func swapPartner() {
        guard case .card(let dealt) = phase, dealt.partner != nil else { return }
        let others = partnerCandidates(for: current, level: dealt.card.level).filter { $0.id != dealt.partner?.id }
        guard let newPartner = others.randomElement() else { return }
        let text = Self.resolve(dealt.card.text, partner: newPartner)
        Haptics.tap()
        withAnimation { phase = .card(DealtCard(card: dealt.card, player: current, partner: newPartner, text: text)) }
    }

    func complete(legendary: Bool = false) {
        guard case .card(let dealt) = phase else { return }
        var points = dealt.card.kind == .dare ? 2 : 1
        points += dealt.card.level == .spicy || dealt.card.level == .extreme ? 1 : 0
        if legendary { points += 2 }
        scores[current.id, default: 0] += points
        Haptics.success()
        nextTurn()
    }

    func chickenOut() {
        let penalty = ContentStore.shared.penalties.randomElement()?.text ?? L("penalty.fallback")
        scores[current.id, default: 0] -= 1
        Haptics.warning()
        withAnimation(.spring) { phase = .penalty(penalty) }
    }

    func finishPenalty() { nextTurn() }
    func finishHotSeat() {
        scores[current.id, default: 0] += 2
        nextTurn()
    }

    /// Bottle finished spinning on `player`.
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
        if round > 1 && round % Self.hotSeatEvery == 0 && players.count >= 3 {
            withAnimation(.spring) { phase = .hotSeat }
        } else {
            withAnimation(.spring) { phase = .choosing }
        }
    }

    /// Fair picker: never the same player twice in a row, players with fewer turns first.
    func pickNextPlayer() -> Player {
        let pool = players.count > 1 ? players.filter { $0.id != lastPlayerID } : players
        let minTurns = pool.map { turnsTaken[$0.id] ?? 0 }.min() ?? 0
        let behind = pool.filter { (turnsTaken[$0.id] ?? 0) == minTurns }
        return behind.randomElement() ?? pool.randomElement() ?? current
    }

    /// Bottle target: weighted towards players who had fewer turns, not the last one.
    func bottleTarget() -> Player { pickNextPlayer() }

    // MARK: Dealing

    private func deal(kind: CardKind, for player: Player) -> DealtCard? {
        let allowed = levels.filter { canUse($0) }
        guard !allowed.isEmpty else { return nil }

        let all = ContentStore.shared.cards + customCards
        var pool = all.filter { allowed.contains($0.level) && $0.kind == kind && !used.contains($0.id) }
        pool = pool.filter { !$0.needsPartner || !partnerCandidates(for: player, level: $0.level).isEmpty }

        if pool.isEmpty {
            // Everything played: reset this kind and start fresh.
            let ids = Set(all.filter { allowed.contains($0.level) && $0.kind == kind }.map(\.id))
            used.subtract(ids)
            pool = all.filter { allowed.contains($0.level) && $0.kind == kind }
                .filter { !$0.needsPartner || !partnerCandidates(for: player, level: $0.level).isEmpty }
        }

        // Pick a level first (fair mix between selected levels), then a card in it.
        let levelsInPool = Array(Set(pool.map(\.level)))
        guard let level = levelsInPool.randomElement(),
              let card = pool.filter({ $0.level == level }).randomElement() else { return nil }

        used.insert(card.id)
        onUse(card.level)

        var partner: Player?
        if card.needsPartner {
            partner = partnerCandidates(for: player, level: card.level).randomElement()
        }
        return DealtCard(card: card, player: player, partner: partner, text: Self.resolve(card.text, partner: partner))
    }

    /// For flirty+ levels: mutual matches first, then people the player is into,
    /// otherwise nobody (card gets skipped). Lower levels: anyone else.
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
        if let first = name.lowercased().first, "aeiouyhàâéèêëîïôûü".contains(first) {
            for (full, short) in [("de {partner}", "d'{partner}"), ("De {partner}", "D'{partner}"),
                                  ("que {partner}", "qu'{partner}"), ("Que {partner}", "Qu'{partner}")]
            where ContentStore.contentLanguage() == "fr" {
                text = text.replacingOccurrences(of: full, with: short)
            }
        }
        return text.replacingOccurrences(of: "{partner}", with: name)
    }
}
