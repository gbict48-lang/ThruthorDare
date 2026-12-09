import SwiftUI
import StoreKit

/// Conversion levers used (all transparent, App Review 3.1.2 compliant):
///  • Curiosity gap: a real Spicy question, blurred.
///  • Anchoring: yearly shown as a tiny weekly price + "save X%" vs weekly.
///  • Default effect: best plan pre-selected.
///  • Risk removal: 3-day trial with a clear timeline + reminder before billing.
///  • Decoy: lifetime one-time purchase makes yearly look cheap.
///  • Delayed close button: user reads the offer first.
struct PaywallView: View {
    let source: PaywallSource
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var selectedID = AppConfig.yearlyID
    @State private var showClose = false
    @State private var teaser = ""
    @State private var glow = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            Theme.background.ignoresSafeArea()
            Circle()
                .fill(RadialGradient(colors: [Color(hex: 0xFF3CAC).opacity(0.5), .clear], center: .center, startRadius: 5, endRadius: 280))
                .frame(width: 560, height: 560)
                .offset(x: -80, y: -220)
                .blur(radius: 20)
                .allowsHitTesting(false)

            ScrollView {
                VStack(spacing: 20) {
                    hero
                    teaserCard
                    features
                    plans
                    if selectedProduct.flatMap({ store.trialDays(of: $0) }) != nil { timeline }
                    cta
                    footer
                }
                .padding(.horizontal, 22)
                .padding(.top, 56)
                .padding(.bottom, 30)
            }
            .scrollIndicators(.hidden)

            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white.opacity(0.55))
                    .frame(width: 36, height: 36)
                    .background(.white.opacity(0.08), in: Circle())
            }
            .padding(.leading, 18)
            .padding(.top, 8)
            .opacity(showClose ? 1 : 0)
            .disabled(!showClose)
        }
        .onAppear {
            teaser = ContentStore.shared.teaser(for: .spicy)
            glow = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                withAnimation(.easeIn(duration: 0.4)) { showClose = true }
            }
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

    // MARK: Sections

    private var hero: some View {
        VStack(spacing: 10) {
            Text("👑")
                .font(.system(size: 64))
                .shadow(color: .yellow.opacity(glow ? 0.8 : 0.2), radius: glow ? 24 : 6)
                .animation(.easeInOut(duration: 1.4).repeatForever(), value: glow)
            Text(headline)
                .font(.system(size: 32, weight: .black, design: .rounded))
                .multilineTextAlignment(.center)
            Text(L("paywall.subtitle"))
                .font(.callout)
                .foregroundStyle(.white.opacity(0.75))
                .multilineTextAlignment(.center)
        }
    }

    private var headline: String {
        switch source {
        case .heatingUp: return L("paywall.headline.heating")
        case .flirtyLimit: return L("paywall.headline.flirty")
        case .lockedLevel: return L("paywall.headline.locked")
        default: return L("paywall.headline")
        }
    }

    private var teaserCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("🌶️ " + Level.spicy.title.uppercased())
                    .font(.caption.weight(.black))
                    .kerning(1.5)
                Spacer()
                Image(systemName: "lock.fill").foregroundStyle(Theme.gold)
            }
            Text(teaser.isEmpty ? "••••••••••••••••••••••" : teaser)
                .font(.title3.weight(.bold))
                .blur(radius: 7)
                .lineLimit(3)
                .accessibilityHidden(true)
        }
        .foregroundStyle(.white)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Level.spicy.gradient))
        .rotationEffect(.degrees(-2))
        .shadow(color: Color(hex: 0xF43F5E).opacity(0.5), radius: 18, y: 8)
    }

    private var features: some View {
        let total = ContentStore.shared.cards.count
        return VStack(alignment: .leading, spacing: 12) {
            feature("🌶️", L("paywall.f.levels"))
            feature("🃏", LF("paywall.f.cards", total))
            feature("✍️", L("paywall.f.custom"))
            feature("🚫", L("paywall.f.noLimits"))
            feature("✨", L("paywall.f.updates"))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass()
    }

    private func feature(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 12) {
            Text(icon).font(.title3).frame(width: 28)
            Text(text).font(.subheadline.weight(.semibold))
            Spacer()
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Color(hex: 0x34D399))
        }
    }

    @ViewBuilder
    private var plans: some View {
        if store.products.isEmpty {
            VStack(spacing: 10) {
                if store.isLoading {
                    ProgressView().tint(.white)
                } else {
                    Text(L("paywall.unavailable")).font(.footnote).foregroundStyle(.white.opacity(0.7))
                    Button(L("paywall.retry")) { Task { await store.load() } }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 120)
        } else {
            VStack(spacing: 10) {
                if let y = store.yearly {
                    planRow(y,
                            title: L("paywall.plan.yearly"),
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
        }
    }

    private func planRow(_ product: Product, title: String, detail: String?, badge: String?) -> some View {
        let selected = selectedID == product.id
        let trial = store.trialDays(of: product)
        return Button {
            Haptics.tap()
            withAnimation(.spring(response: 0.3)) { selectedID = product.id }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(selected ? AnyShapeStyle(Theme.fire) : AnyShapeStyle(Color.white.opacity(0.4)))
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(title).font(.headline)
                        if let t = trial {
                            Text(LF("paywall.trialBadge", t))
                                .font(.caption2.weight(.black))
                                .padding(.horizontal, 7).padding(.vertical, 3)
                                .background(Color(hex: 0x34D399), in: Capsule())
                                .foregroundStyle(.black)
                        }
                    }
                    if let d = detail {
                        Text(d).font(.caption).foregroundStyle(.white.opacity(0.7))
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(product.displayPrice).font(.headline.weight(.heavy))
                    Text(store.periodText(of: product)).font(.caption2).foregroundStyle(.white.opacity(0.6))
                }
            }
            .foregroundStyle(.white)
            .padding(16)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(selected ? AnyShapeStyle(Theme.fire) : AnyShapeStyle(Theme.stroke), lineWidth: selected ? 2.5 : 1)
            )
            .overlay(alignment: .topTrailing) {
                if let b = badge {
                    Text(b)
                        .font(.caption2.weight(.black))
                        .padding(.horizontal, 9).padding(.vertical, 4)
                        .background(Theme.gold, in: Capsule())
                        .foregroundStyle(.black)
                        .offset(x: -12, y: -10)
                }
            }
        }
        .buttonStyle(PressableStyle())
    }

    private var timeline: some View {
        VStack(alignment: .leading, spacing: 14) {
            timelineRow("lock.open.fill", L("paywall.tl.today"), L("paywall.tl.todayDetail"), color: Color(hex: 0x34D399))
            timelineRow("bell.fill", L("paywall.tl.reminder"), L("paywall.tl.reminderDetail"), color: Color(hex: 0xFBBF24))
            timelineRow("star.fill", L("paywall.tl.end"), L("paywall.tl.endDetail"), color: Color(hex: 0xFF3CAC))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass()
    }

    private func timelineRow(_ icon: String, _ title: String, _ detail: String, color: Color) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.subheadline)
                .foregroundStyle(.black)
                .frame(width: 30, height: 30)
                .background(color, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.bold))
                Text(detail).font(.caption).foregroundStyle(.white.opacity(0.7))
            }
        }
    }

    private var cta: some View {
        VStack(spacing: 10) {
            Button {
                guard let product = selectedProduct else { return }
                Haptics.heavy()
                Task { await store.purchase(product) }
            } label: {
                HStack {
                    if store.purchaseInFlight { ProgressView().tint(.white) }
                    Text(ctaTitle)
                }
            }
            .buttonStyle(BigButtonStyle(gradient: Theme.fire))
            .disabled(selectedProduct == nil || store.purchaseInFlight)
            .scaleEffect(glow ? 1.0 : 0.97)
            .animation(.easeInOut(duration: 1.1).repeatForever(), value: glow)

            Text(ctaSubtitle)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.7))
                .multilineTextAlignment(.center)
        }
    }

    private var ctaTitle: String {
        guard let p = selectedProduct else { return L("paywall.continue") }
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

    private var footer: some View {
        HStack(spacing: 18) {
            Button(L("paywall.restore")) { Task { await store.restore() } }
            Button(L("paywall.terms.link")) { openURL(AppConfig.termsURL) }
            Button(L("paywall.privacy")) { openURL(AppConfig.privacyURL) }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.white.opacity(0.55))
    }
}
