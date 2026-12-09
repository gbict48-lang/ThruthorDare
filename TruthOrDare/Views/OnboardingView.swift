import SwiftUI

/// 3 quick steps. Investing effort (adding players) before the paywall
/// raises perceived value (IKEA effect), then the soft paywall shows the trial.
struct OnboardingView: View {
    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @State private var step = 0
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $step) {
                intro.tag(0)
                levelsPage.tag(1)
                PlayersEditorList(compact: true)
                    .padding(.top, 20)
                    .tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))

            Button {
                Haptics.tap()
                if step < 2 {
                    withAnimation { step += 1 }
                } else {
                    app.hasOnboarded = true
                    if !store.isPremium {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { app.showPaywall(.onboarding) }
                    }
                }
            } label: {
                Text(step < 2 ? L("onboarding.next") : L("onboarding.letsgo"))
            }
            .buttonStyle(BigButtonStyle(gradient: Theme.fire))
            .disabled(step == 2 && app.players.count < 2)
            .opacity(step == 2 && app.players.count < 2 ? 0.5 : 1)
            .padding(.horizontal, 24)
            .padding(.bottom, 12)

            if step == 2 && app.players.count < 2 {
                Text(L("players.needTwo"))
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.6))
                    .padding(.bottom, 8)
            }
        }
    }

    private var intro: some View {
        VStack(spacing: 24) {
            Spacer()
            Text("🍾")
                .font(.system(size: 110))
                .rotationEffect(.degrees(pulse ? 18 : -18))
                .animation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true), value: pulse)
                .onAppear { pulse = true }
            Text(AppConfig.appName)
                .font(.system(size: 44, weight: .black, design: .rounded))
                .foregroundStyle(Theme.brand)
                .multilineTextAlignment(.center)
            Text(L("onboarding.tagline"))
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white.opacity(0.8))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            HStack(spacing: 6) {
                ForEach(0..<5) { _ in Image(systemName: "star.fill").foregroundStyle(Theme.gold) }
            }
            Text(L("onboarding.social"))
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.6))
            Spacer()
        }
    }

    private var levelsPage: some View {
        VStack(spacing: 18) {
            Spacer()
            Text(L("onboarding.levels.title"))
                .font(.system(size: 32, weight: .black, design: .rounded))
                .multilineTextAlignment(.center)
            VStack(spacing: 10) {
                ForEach(Level.allCases) { level in
                    HStack {
                        Text(level.emoji).font(.title)
                        VStack(alignment: .leading) {
                            Text(level.title).font(.headline)
                            Text(level.subtitle).font(.caption).foregroundStyle(.white.opacity(0.7))
                        }
                        Spacer()
                        if level.isPremium {
                            Image(systemName: "lock.fill").foregroundStyle(Theme.gold)
                        }
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 18).fill(level.gradient).opacity(0.35))
                }
            }
            .padding(.horizontal, 24)
            Spacer()
        }
    }
}
