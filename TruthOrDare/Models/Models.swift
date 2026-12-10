import SwiftUI

// MARK: - Gender & attraction

enum Gender: String, Codable, CaseIterable, Identifiable, Hashable {
    case man, woman, other

    var id: String { rawValue }

    var label: String { L("gender.\(rawValue)") }
    var pluralLabel: String { L("gender.plural.\(rawValue)") }

    var symbol: String {
        switch self {
        case .man: return "♂"
        case .woman: return "♀"
        case .other: return "⚧"
        }
    }
}

// MARK: - Player

struct Player: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var gender: Gender
    /// Who this player is into. Used to pick partners for flirty+ dares.
    var interestedIn: Set<Gender>
    var avatar: String

    static let avatars = ["😈", "🔥", "😎", "🦊", "🐯", "👑", "💋", "🍒", "🌶️", "🦄", "👽", "🐙", "🍑", "🎲", "⚡️", "🌙"]

    /// True when `self` would like `other`.
    func isInto(_ other: Player) -> Bool { interestedIn.contains(other.gender) }

    func isMutualMatch(with other: Player) -> Bool { isInto(other) && other.isInto(self) }
}

// MARK: - Levels

enum Level: String, Codable, CaseIterable, Identifiable, Hashable {
    case chill, party, flirty, spicy, extreme

    var id: String { rawValue }

    var title: String { L("level.\(rawValue).title") }
    var subtitle: String { L("level.\(rawValue).subtitle") }

    var emoji: String {
        switch self {
        case .chill: return "🧊"
        case .party: return "🎉"
        case .flirty: return "😏"
        case .spicy: return "🌶️"
        case .extreme: return "🔥"
        }
    }

    /// Requires Premium (flirty has a small free daily taste).
    var isPremium: Bool { self == .flirty || self == .spicy || self == .extreme }

    /// Needs the 18+ confirmation.
    var isAdult: Bool { self == .spicy || self == .extreme }

    /// From this level on, partners are chosen by attraction.
    var usesAttraction: Bool { self == .flirty || self == .spicy || self == .extreme }

    /// Neon accent per level.
    var accent: Color {
        switch self {
        case .chill: return Neon.truth
        case .party: return Neon.yellow
        case .flirty: return Neon.violet
        case .spicy: return Neon.magenta
        case .extreme: return Neon.dare
        }
    }

    /// Intensity 1–5 flames.
    var flames: Int {
        switch self {
        case .chill: return 1
        case .party: return 2
        case .flirty: return 3
        case .spicy: return 4
        case .extreme: return 5
        }
    }
}

// MARK: - Game kinds

enum GameKind: String, Codable, CaseIterable, Identifiable {
    case truthOrDare, neverHaveIEver, mostLikely

    var id: String { rawValue }
    var title: String { L("kind.\(rawValue).title") }
    var subtitle: String { L("kind.\(rawValue).subtitle") }

    var accent: Color {
        switch self {
        case .truthOrDare: return Neon.magenta
        case .neverHaveIEver: return Neon.violet
        case .mostLikely: return Neon.yellow
        }
    }

    var emoji: String {
        switch self {
        case .truthOrDare: return "🍾"
        case .neverHaveIEver: return "🙊"
        case .mostLikely: return "👉"
        }
    }
}

// MARK: - Cards

enum CardKind: String, Codable, Hashable {
    case truth = "t"
    case dare = "d"
    case never = "n"
    case likely = "m"

    var title: String {
        switch self {
        case .truth: return L("game.truth")
        case .dare: return L("game.dare")
        case .never: return L("kind.neverHaveIEver.title")
        case .likely: return L("kind.mostLikely.title")
        }
    }

    var color: Color {
        switch self {
        case .truth: return Neon.truth
        case .dare: return Neon.dare
        case .never: return Neon.violet
        case .likely: return Neon.yellow
        }
    }
}

struct Card: Codable, Identifiable, Hashable {
    let id: String
    let level: Level
    let kind: CardKind
    let text: String
    var isCustom: Bool = false

    var needsPartner: Bool { text.contains("{partner}") }

    enum CodingKeys: String, CodingKey {
        case id, level = "l", kind = "k", text = "x", isCustom = "c"
    }

    init(id: String, level: Level, kind: CardKind, text: String, isCustom: Bool = false) {
        self.id = id
        self.level = level
        self.kind = kind
        self.text = text
        self.isCustom = isCustom
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        level = try c.decode(Level.self, forKey: .level)
        kind = try c.decode(CardKind.self, forKey: .kind)
        text = try c.decode(String.self, forKey: .text)
        isCustom = try c.decodeIfPresent(Bool.self, forKey: .isCustom) ?? false
    }
}

struct Penalty: Codable, Identifiable, Hashable {
    let id: String
    let text: String

    enum CodingKeys: String, CodingKey { case id, text = "x" }
}

/// A card dealt to a specific player, with {partner} resolved.
struct DealtCard: Identifiable, Equatable {
    let id = UUID()
    let card: Card
    let player: Player
    let partner: Player?
    let text: String
    /// Variable reward: a "lucky card" counts double.
    var lucky: Bool = false
}

/// How long a game lasts. 0 = endless.
enum GameLength: Int, Codable, CaseIterable, Identifiable {
    case short = 10, normal = 20, long = 35, endless = 0
    var id: Int { rawValue }
    var title: String { L("length.\(self)") }
    var rounds: Int { rawValue }
}

enum GameMode: String, Codable, CaseIterable, Identifiable {
    case turns, bottle
    var id: String { rawValue }
    var title: String { L("mode.\(rawValue)") }
    var icon: String { self == .turns ? "arrow.triangle.2.circlepath" : "arrow.clockwise.circle" }
}
