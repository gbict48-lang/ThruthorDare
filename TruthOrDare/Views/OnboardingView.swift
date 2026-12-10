import SwiftUI

/// 3 quick steps. Adding players before the paywall raises perceived value
/// (IKEA effect); then the soft paywall shows the trial.
struct OnboardingView: View {
    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @State private var step = 0
    @State private var float = false
    @State private var showPlayers = false

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $step) {
                intro.tag(0)
                modesPage.tag(1)
                playersPage.tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))

            Button {
                Haptics.tap()
                if step < 2 {
                    withAnimation { step += 1 }
                } else {
                    app.hasOnboarded = true
                    if !store.isPremium {
                        let appState = app
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { appState.showPaywall(.onboarding) }
                    }
                }
            } label: {
                Text(step < 2 ? L("onboarding.next") : L("onboarding.letsgo"))
            }
            .buttonStyle(NeonButtonStyle(kind: .primary(Neon.magenta), height: 64, fontSize: 20))
            .disabled(step == 2 && app.players.count < 2)
            .padding(.horizontal, Neon.padding)
            .padding(.bottom, 12)
        }
        .neonBackground(step == 1 ? Neon.violet : Neon.magenta, step == 2 ? Neon.truth : Neon.violet)
        .sheet(isPresented: $showPlayers) { PlayersSheet() }
    }

    private var intro: some View {
        VStack(spacing: 22) {
            Spacer()
            Text("🍾")
                .font(.system(size: 120))
                .rotationEffect(.degrees(float ? 8 : -8))
                .offset(y: float ? -8 : 0)
                .animation(.easeInOut(duration: 2).repeatForever(autoreverses: true), value: float)
                .onAppear {
                    float = true
                    // Ask right away: notifications are a big part of the fun (party nights).
                    if !app.notificationsAsked {
                        app.notificationsAsked = true
                        Task { _ = await Notifier.requestPermission() }
                    }
                }
            Text(AppConfig.appName)
                .font(AppFont.black(36))
                .foregroundStyle(Neon.text)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text(L("onboarding.tagline"))
                .font(AppFont.medium(17))
                .foregroundStyle(Neon.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Spacer()
        }
        .padding(.horizontal, Neon.padding)
    }

    private var modesPage: some View {
        VStack(alignment: .leading, spacing: 14) {
            Spacer()
            Text(L("onboarding.levels.title"))
                .font(AppFont.display(26))
                .foregroundStyle(Neon.text)
            ForEach(Level.allCases) { level in
                HStack(spacing: 12) {
                    Text(level.emoji).font(.system(size: 30))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(level.title).font(AppFont.display(15)).foregroundStyle(Neon.ink)
                        Flames(count: level.flames, lit: Neon.ink)
                    }
                    Spacer(minLength: 0)
                    if level.isPremium { Image(systemName: "lock.fill").foregroundStyle(Neon.ink.opacity(0.7)) }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(level.accent, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .neonGlow(level.accent, opacity: 0.25)
            }
            Spacer()
        }
        .padding(.horizontal, Neon.padding)
    }

    private var playersPage: some View {
        VStack(alignment: .leading, spacing: 16) {
            Spacer()
            Text(L("players.title"))
                .font(AppFont.display(28))
                .foregroundStyle(Neon.text)
            Text(L("players.subtitle"))
                .font(AppFont.body(15))
                .foregroundStyle(Neon.muted)
            PlayerChips(players: app.players)
            Button { showPlayers = true } label: {
                Label(L("players.add"), systemImage: "person.badge.plus")
            }
            .buttonStyle(NeonButtonStyle(kind: .secondary))
            if app.players.count < 2 {
                Text(L("players.needTwo")).font(AppFont.medium(13)).foregroundStyle(Neon.muted)
            }
            Spacer()
        }
        .padding(.horizontal, Neon.padding)
    }
}

/// Wrapping row of player chips.
struct PlayerChips: View {
    let players: [Player]
    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(players) { p in
                HStack(spacing: 6) {
                    Text(p.avatar)
                    Text(p.name).font(AppFont.bold(14)).foregroundStyle(Neon.text).lineLimit(1)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Neon.raised, in: Capsule())
            }
        }
    }
}

/// Minimal flow layout (wraps children to new lines).
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, width: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                x = 0; y += rowHeight + spacing; rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            width = max(width, min(x, maxWidth))
        }
        return CGSize(width: width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX; y += rowHeight + spacing; rowHeight = 0
            }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
