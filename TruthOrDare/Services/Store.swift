import StoreKit
import Observation

/// StoreKit 2: weekly + yearly subscription (both with a 3-day free trial
/// configured in App Store Connect) and a one-time lifetime unlock.
@MainActor
@Observable
final class Store {
    private(set) var products: [Product] = []
    private(set) var isPremium = false
    private(set) var isEligibleForTrial = true
    private(set) var isLoading = false
    private(set) var trialEndDate: Date?
    var purchaseInFlight = false
    var errorMessage: String?

    @ObservationIgnored private var updatesTask: Task<Void, Never>?

    init() {
        isPremium = UserDefaults.standard.bool(forKey: "premiumCache")
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                }
                await self?.refreshEntitlements()
            }
        }
        Task { await load() }
    }

    var weekly: Product? { products.first { $0.id == AppConfig.weeklyID } }
    var yearly: Product? { products.first { $0.id == AppConfig.yearlyID } }
    var lifetime: Product? { products.first { $0.id == AppConfig.lifetimeID } }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            products = try await Product.products(for: AppConfig.allProductIDs)
        } catch {
            errorMessage = error.localizedDescription
        }
        if let info = (yearly ?? weekly)?.subscription {
            isEligibleForTrial = await info.isEligibleForIntroOffer
        }
        await refreshEntitlements()
    }

    func refreshEntitlements() async {
        var active = false
        var trialEnd: Date?
        for await result in Transaction.currentEntitlements {
            guard case .verified(let t) = result,
                  AppConfig.allProductIDs.contains(t.productID),
                  t.revocationDate == nil else { continue }
            if let exp = t.expirationDate, exp < Date() { continue }
            active = true
            if t.offerType == .introductory, let exp = t.expirationDate {
                trialEnd = exp
            }
        }
        isPremium = active
        trialEndDate = trialEnd
        UserDefaults.standard.set(active, forKey: "premiumCache")
        Notifier.scheduleTrialReminder(endDate: trialEnd)
        if active { Notifier.scheduleSpicyTeaser(isPremium: true) }
    }

    @discardableResult
    func purchase(_ product: Product) async -> Bool {
        purchaseInFlight = true
        defer { purchaseInFlight = false }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                guard case .verified(let transaction) = verification else {
                    errorMessage = L("paywall.unverified")
                    return false
                }
                await transaction.finish()
                await refreshEntitlements()
                return isPremium
            case .pending:
                errorMessage = L("paywall.pending")
                return false
            case .userCancelled:
                return false
            @unknown default:
                return false
            }
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func restore() async {
        purchaseInFlight = true
        defer { purchaseInFlight = false }
        do { try await AppStore.sync() } catch { errorMessage = error.localizedDescription }
        await refreshEntitlements()
    }

    // MARK: Display helpers

    /// "€0.58 / week" for the yearly plan — makes the big price feel tiny.
    func weeklyEquivalent(of product: Product) -> String? {
        guard let period = product.subscription?.subscriptionPeriod else { return nil }
        let weeks: Decimal
        switch period.unit {
        case .year: weeks = 52 * Decimal(period.value)
        case .month: weeks = Decimal(period.value) * 52 / 12
        case .week: weeks = Decimal(period.value)
        case .day: weeks = Decimal(period.value) / 7
        @unknown default: return nil
        }
        guard weeks > 0 else { return nil }
        return (product.price / weeks).formatted(product.priceFormatStyle)
    }

    /// Savings of yearly vs. paying weekly for a year, e.g. 85.
    var yearlySavingsPercent: Int? {
        guard let w = weekly, let y = yearly, w.price > 0 else { return nil }
        let yearOfWeekly = w.price * 52
        let ratio = NSDecimalNumber(decimal: y.price / yearOfWeekly).doubleValue
        let pct = Int(((1 - ratio) * 100).rounded())
        return pct > 0 ? pct : nil
    }

    func trialDays(of product: Product) -> Int? {
        guard isEligibleForTrial,
              let offer = product.subscription?.introductoryOffer,
              offer.paymentMode == .freeTrial else { return nil }
        let p = offer.period
        switch p.unit {
        case .day: return p.value
        case .week: return p.value * 7
        case .month: return p.value * 30
        case .year: return p.value * 365
        @unknown default: return nil
        }
    }

    func periodText(of product: Product) -> String {
        guard let period = product.subscription?.subscriptionPeriod else { return L("paywall.once") }
        switch period.unit {
        case .day where period.value == 7: return L("paywall.perWeek") // App Store reports 1 week as 7 days
        case .week: return L("paywall.perWeek")
        case .month: return L("paywall.perMonth")
        case .year: return L("paywall.perYear")
        default: return ""
        }
    }
}
