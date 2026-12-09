import Foundation

/// Loads truths/dares in the device language (content_<lang>.json), with English as
/// per-card fallback so a partially translated file never loses cards.
final class ContentStore {
    static let shared = ContentStore()

    private(set) var cards: [Card] = []
    private(set) var penalties: [Penalty] = []

    private struct ContentFile: Decodable {
        let cards: [Card]
        let penalties: [Penalty]
    }

    private init() { reload() }

    func reload() {
        let english = Self.loadFile("en")
        var cardsById: [String: Card] = [:]
        var order: [String] = []
        for c in english?.cards ?? [] { cardsById[c.id] = c; order.append(c.id) }
        var penaltyById: [String: Penalty] = [:]
        var penaltyOrder: [String] = []
        for p in english?.penalties ?? [] { penaltyById[p.id] = p; penaltyOrder.append(p.id) }

        let lang = Self.contentLanguage()
        if lang != "en", let local = Self.loadFile(lang) {
            // Only show cards that exist in the device language: never mix languages.
            let localIds = Set(local.cards.map(\.id))
            for c in local.cards where cardsById[c.id] != nil { cardsById[c.id] = c }
            order = order.filter { localIds.contains($0) }
            for p in local.penalties where penaltyById[p.id] != nil { penaltyById[p.id] = p }
        }
        cards = order.compactMap { cardsById[$0] }
        penalties = penaltyOrder.compactMap { penaltyById[$0] }
    }

    func cards(for level: Level, kind: CardKind) -> [Card] {
        cards.filter { $0.level == level && $0.kind == kind }
    }

    /// One example from a premium level, used blurred on the paywall as a teaser.
    func teaser(for level: Level) -> String {
        let pool = cards.filter { $0.level == level && !$0.needsPartner }
        return pool.randomElement()?.text ?? ""
    }

    /// The UI language iOS picked for this app (matches *.lproj), mapped to a content file.
    static func contentLanguage() -> String {
        let preferred = Bundle.main.preferredLocalizations.first ?? "en"
        let candidates = [preferred, String(preferred.prefix(2))]
        for code in candidates where Bundle.main.url(forResource: "content_\(code)", withExtension: "json") != nil {
            return code
        }
        return "en"
    }

    private static func loadFile(_ code: String) -> ContentFile? {
        guard let url = Bundle.main.url(forResource: "content_\(code)", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        do {
            return try JSONDecoder().decode(ContentFile.self, from: data)
        } catch {
            print("⚠️ content_\(code).json failed to decode: \(error)")
            return nil
        }
    }
}
