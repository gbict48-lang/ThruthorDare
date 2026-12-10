import SwiftUI
import StoreKit

/// Conversion levers (all transparent, App Review 3.1.2 compliant):
///  • Curiosity gap: a real Spicy question, blurred.
///  • Anchoring: yearly as a tiny weekly price + "save X%".
///  • Default effect: best available plan pre-selected.
///  • Risk removal: 3-day trial with a clear timeline, "no payment today".
///  • Decoy: lifetime one-time purchase makes yearly look cheap.
///  • Personalisation: the group's own names in the subtitle.
///  • Loss aversion: real counts of the cards still locked for them.
///  • Autonomy: on first launch a clear "continue free" path (no dark pattern).
struct PaywallView: View {
    let source: PaywallSource
    @Environment(Store.self) private var store
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var selectedID: String?
    @State private var teaser = ""
    @State private var showClose = false
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 0) {
            // Top bar: close always inside the safe area.
            HStack {
                Spacer()
                Button { dismiss() } label: { IconCircle(systemName: "xmark", tint: Neon.muted) }
                    .opacity(showClose ? 1 : 0.25)
                    .accessibilityLabel(L("paywall.notNow"))
            }
            .padding(.horizontal, Neon.padding)
            .padding(.top, 6)

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 18) {
                        hero
                        teaserCard
                        lockedCounts
                        features
                        plans.id("plans")
                        if selectedProduct.flatMap({ store.trialDays(of: $0) }) != nil { timeline }
                    }
                    .padding(.horizontal, Neon.padding)
                    .padding(.bottom, 12)
                }
                .scrollIndicators(.hidden)
#if DEBUG
                .task {
                    // Review screenshots: show the plans themselves.
                    guard ScreenshotMode.plan != nil else { return }
                    try? await Task.sleep(for: .seconds(5))
                    proxy.scrollTo("plans", anchor: .center)
                }
#endif
            }

            cta
                .padding(.horizontal, Neon.padding)
                .padding(.top, 8)
        }
        .neonBackground(Neon.magenta, Neon.yellow)
        .onAppear {
            teaser = ContentStore.shared.teaser(for: .spicy)
            pulse = true
            pickDefault()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                withAnimation(.easeIn(duration: 0.3)) { showClose = true }
            }
            if store.products.isEmpty { Task { await store.load() } }
        }
        .onChange(of: store.products.count) { _, _ in pickDefault() }
        .onDisappear {
            if !store.isPremium { Notifier.schedulePaywallFollowUp(isPremium: false) }
        }
        .onChange(of: store.isPremium) { _, premium in
            if premium { Haptics.success(); dismiss() }
        }
        .alert(L("paywall.error"), isPresented: Binding(get: { store.errorMessage != nil },
                                                        set: { if !$0 { store.errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(store.errorMessage ?? "")
        }
    }

    private var selectedProduct: Product? { store.products.first { $0.id == selectedID } }

    /// Pre-select the best plan that actually loaded: yearly → weekly → lifetime.
    private func pickDefault() {
#if DEBUG
        if let plan = ScreenshotMode.plan, let p = store.products.first(where: { $0.id.hasSuffix(plan) }) {
            selectedID = p.id
            return
        }
#endif
        if selectedProduct != nil { return }
        selectedID = (store.yearly ?? store.weekly ?? store.lifetime)?.id
    }

    // MARK: Sections

    private var hero: some View {
        VStack(spacing: 8) {
            Text("👑")
                .font(.system(size: 56))
                .pulsing(from: 0.96, to: 1.06, duration: 1.3)
            Text(headline)
                .font(AppFont.display(26))
                .foregroundStyle(Neon.text)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
            Text(subtitle)
                .font(AppFont.body(15))
                .foregroundStyle(Neon.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private var headline: String {
        switch source {
        case .onboarding: return L("paywall.headline.onboarding")
        case .heatingUp: return L("paywall.headline.heating")
        case .flirtyLimit: return L("paywall.headline.flirty")
        case .lockedLevel: return L("paywall.headline.locked")
        default: return L("paywall.headline")
        }
    }

    private var subtitle: String {
        let names = app.players.prefix(4).map(\.name)
        guard names.count >= 2 else { return L("paywall.subtitle") }
        return LF("paywall.subtitle.players", ListFormatter.localizedString(byJoining: names))
    }

    /// Real numbers of what's behind the lock (loss aversion, never invented).
    private var lockedCounts: some View {
        let cards = ContentStore.shared.cards
        let levels: [Level] = [.flirty, .spicy, .extreme]
        return VStack(alignment: .leading, spacing: 10) {
            Text(L("paywall.locked.title"))
                .font(AppFont.bold(13))
                .foregroundStyle(Neon.muted)
            HStack(spacing: 8) {
                ForEach(levels) { level in
                    let n = cards.filter { $0.level == level }.count
                    VStack(spacing: 4) {
                        Text(level.emoji).font(.system(size: 22))
                        Text(level.title)
                            .font(AppFont.display(12))
                            .foregroundStyle(Neon.text)
                            .lineLimit(1).minimumScaleFactor(0.6)
                        Text(LF("paywall.locked.cards", n))
                            .font(AppFont.bold(12))
                            .foregroundStyle(level.accent)
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Neon.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(alignment: .topTrailing) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Neon.muted)
                            .padding(8)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var teaserCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Badge(text: "🌶️ " + Level.spicy.title, color: Neon.bg, textColor: Neon.text)
                Spacer(minLength: 0)
                Image(systemName: "lock.fill").foregroundStyle(Neon.ink)
            }
            Text(teaser.isEmpty ? "••••••••••••••••••••••" : teaser)
                .font(AppFont.bold(18))
                .foregroundStyle(Neon.ink)
                .blur(radius: 6)
                .lineLimit(3)
                .accessibilityHidden(true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Neon.magenta, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .neonGlow(Neon.magenta, opacity: 0.4)
    }

    private var features: some View {
        let total = ContentStore.shared.cards.count
        return VStack(alignment: .leading, spacing: 12) {
            feature("🌶️", L("paywall.f.levels"))
            feature("🃏", LF("paywall.f.cards", total))
            feature("🙊", L("paywall.f.modes"))
            feature("✍️", L("paywall.f.custom"))
            feature("🚫", L("paywall.f.noLimits"))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Neon.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func feature(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 12) {
            Text(icon).font(.system(size: 20)).frame(width: 28)
            Text(text).font(AppFont.bold(15)).foregroundStyle(Neon.text).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Neon.green)
        }
    }

    @ViewBuilder
    private var plans: some View {
        if store.products.isEmpty {
            VStack(spacing: 10) {
                if store.isLoading {
                    ProgressView().tint(Neon.text)
                } else {
                    Text(L("paywall.unavailable")).font(AppFont.medium(14)).foregroundStyle(Neon.muted).multilineTextAlignment(.center)
                    Button(L("paywall.retry")) { Task { await store.load() } }
                        .buttonStyle(NeonButtonStyle(kind: .secondary, height: 44, fontSize: 14))
                }
            }
            .frame(maxWidth: .infinity, minHeight: 100)
        } else {
            VStack(spacing: 12) {
                if let y = store.yearly {
                    planRow(y, title: L("paywall.plan.yearly"),
                            detail: store.weeklyEquivalent(of: y).map { LF("paywall.perWeekOnly", $0) },
                            badge: store.yearlySavingsPercent.map { LF("paywall.save", $0) } ?? L("paywall.bestValue"))
                }
                if let w = store.weekly {
                    planRow(w, title: L("paywall.plan.weekly"), detail: nil, badge: nil)
                }
                if let l = store.lifetime {
                    planRow(l, title: L("paywall.plan.lifetime"), detail: L("paywall.lifetimeDetail"), badge: nil)
                }
            }
            .padding(.top, 6)
        }
    }

    private func planRow(_ product: Product, title: String, detail: String?, badge: String?) -> some View {
        let selected = selectedID == product.id
        let trial = store.trialDays(of: product)
        return Button {
            Haptics.tap()
            withAnimation(.spring(response: 0.3)) { selectedID = product.id }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(selected ? Neon.yellow : Neon.border)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(AppFont.display(15)).foregroundStyle(Neon.text)
                    if let t = trial {
                        Badge(text: LF("paywall.trialBadge", t), color: Neon.green)
                    }
                    if let d = detail {
                        Text(d).font(AppFont.medium(13)).foregroundStyle(Neon.muted)
                    }
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(product.displayPrice).font(AppFont.display(16)).foregroundStyle(Neon.text)
                        .lineLimit(1).minimumScaleFactor(0.7)
                    Text(store.periodText(of: product)).font(AppFont.medium(12)).foregroundStyle(Neon.muted)
                }
            }
            .padding(16)
            .background(Neon.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(selected ? Neon.yellow : Neon.border, lineWidth: selected ? 2.5 : 1.5))
            .neonGlow(Neon.yellow, opacity: selected ? 0.3 : 0)
            .overlay(alignment: .topTrailing) {
                if let b = badge { Badge(text: b).offset(x: -14, y: -10) }
            }
        }
        .buttonStyle(PressableStyle())
    }

    private var timeline: some View {
        VStack(alignment: .leading, spacing: 14) {
            timelineRow("lock.open.fill", L("paywall.tl.today"), L("paywall.tl.todayDetail"), color: Neon.green)
            timelineRow("flame.fill", L("paywall.tl.reminder"), L("paywall.tl.day2Detail"), color: Neon.yellow)
            timelineRow("star.fill", L("paywall.tl.end"), L("paywall.tl.endDetail"), color: Neon.magenta)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Neon.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func timelineRow(_ icon: String, _ title: String, _ detail: String, color: Color) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Neon.ink)
                .frame(width: 30, height: 30)
                .background(color, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(AppFont.bold(15)).foregroundStyle(Neon.text)
                Text(detail).font(AppFont.body(13)).foregroundStyle(Neon.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var cta: some View {
        VStack(spacing: 8) {
            Button {
                guard let product = selectedProduct else {
                    Task { await store.load() }
                    return
                }
                Haptics.heavy()
                Task { await store.purchase(product) }
            } label: {
                HStack(spacing: 10) {
                    if store.purchaseInFlight { ProgressView().tint(Neon.ink) }
                    Text(ctaTitle)
                }
            }
            .buttonStyle(NeonButtonStyle(kind: .primary(Neon.yellow), height: 64, fontSize: 18))
            .disabled(store.purchaseInFlight)
            .id(ctaTitle) // new view per title: no cross-fade glitches

            if selectedProduct.flatMap({ store.trialDays(of: $0) }) != nil {
                Text(L("paywall.noPaymentNow"))
                    .font(AppFont.bold(13))
                    .foregroundStyle(Neon.green)
                    .multilineTextAlignment(.center)
            }

            Text(ctaSubtitle)
                .font(AppFont.medium(12))
                .foregroundStyle(Neon.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if source == .onboarding {
                Button { dismiss() } label: {
                    VStack(spacing: 2) {
                        Text(L("paywall.free.button"))
                        Text(L("paywall.free.detail"))
                            .font(AppFont.medium(11))
                            .foregroundStyle(Neon.muted)
                    }
                }
                .buttonStyle(NeonButtonStyle(kind: .secondary, height: 54, fontSize: 14))
            }

            HStack(spacing: 16) {
                Button(L("paywall.notNow")) { dismiss() }
                Button(L("paywall.restore")) { Task { await store.restore() } }
                Button(L("paywall.terms.link")) { openURL(AppConfig.termsURL) }
                Button(L("paywall.privacy")) { openURL(AppConfig.privacyURL) }
            }
            .font(AppFont.bold(12))
            .foregroundStyle(Neon.muted)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.bottom, 4)
        }
    }

    private var ctaTitle: String {
        guard let p = selectedProduct else { return store.isLoading ? L("paywall.loading") : L("paywall.retry") }
        if let days = store.trialDays(of: p) { return LF("paywall.cta.trial", days) }
        return p.subscription == nil ? L("paywall.cta.lifetime") : L("paywall.continue")
    }

    /// Clear terms right under the button (required by App Review).
    private var ctaSubtitle: String {
        guard let p = selectedProduct else { return "" }
        if p.subscription == nil { return L("paywall.oneTime") }
        let price = "\(p.displayPrice) \(store.periodText(of: p))"
        if let days = store.trialDays(of: p) { return LF("paywall.terms.trial", days, price) }
        return LF("paywall.terms", price)
    }
}
