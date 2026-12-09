import SwiftUI
import StoreKit

struct GameView: View {
    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var engine: GameEngine

    @State private var showScores = false
    @State private var showResults = false
    @State private var confirmEnd = false
    @State private var paywall: PaywallSource?
    @State private var softPaywallShown = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            backgroundGlow

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                content
                    .padding(.horizontal, 20)
                Spacer(minLength: 0)
            }
        }
        .sheet(isPresented: $showScores) { ScoreSheet(engine: engine) }
        .fullScreenCover(isPresented: $showResults) {
            ResultsView(engine: engine) {
                showResults = false
                dismiss()
            }
        }
        .fullScreenCover(item: $paywall) { source in
            PaywallView(source: source)
        }
        .confirmationDialog(L("game.endConfirm"), isPresented: $confirmEnd, titleVisibility: .visible) {
            Button(L("game.endShowResults")) { showResults = true }
            Button(L("game.endQuit"), role: .destructive) { dismiss() }
            Button(L("common.cancel"), role: .cancel) {}
        }
        .onChange(of: engine.cardsDealt) { _, count in
            // Peak moment: the game is fun, show what's behind the lock (once per game).
            if !store.isPremium && !softPaywallShown && count == AppConfig.softPaywallAfterCards {
                softPaywallShown = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { paywall = .heatingUp }
            }
        }
    }

    private var accent: [Color] {
        if case .card(let dealt) = engine.phase { return dealt.card.level.colors }
        return [Color(hex: 0xFF3CAC), Color(hex: 0x784BA0)]
    }

    private var backgroundGlow: some View {
        Circle()
            .fill(RadialGradient(colors: [accent[0].opacity(0.45), .clear], center: .center, startRadius: 10, endRadius: 320))
            .frame(width: 640, height: 640)
            .blur(radius: 30)
            .offset(y: -120)
            .animation(.easeInOut(duration: 0.6), value: accent.description)
            .allowsHitTesting(false)
    }

    private var topBar: some View {
        HStack {
            Button { confirmEnd = true } label: {
                Image(systemName: "xmark").font(.headline).frame(width: 42, height: 42).glass(radius: 21)
            }
            Spacer()
            Text(LF("game.round", engine.round))
                .font(.subheadline.weight(.bold))
                .padding(.horizontal, 14).padding(.vertical, 8)
                .glass(radius: 16)
            Spacer()
            Button { showScores = true } label: {
                Image(systemName: "trophy.fill").font(.headline).foregroundStyle(Theme.gold)
                    .frame(width: 42, height: 42).glass(radius: 21)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    @ViewBuilder
    private var content: some View {
        switch engine.phase {
        case .spinning:
            SpinBottleView(players: engine.players, target: { engine.bottleTarget() }) { p in
                engine.bottleLanded(on: p)
            }
        case .choosing:
            ChooseView(engine: engine) { kind in
                let ok: Bool = kind.map { engine.choose($0) } ?? engine.chooseRandom()
                if !ok { paywall = .flirtyLimit }
            }
            .transition(.scale(scale: 0.9).combined(with: .opacity))
        case .card(let dealt):
            DealtCardView(dealt: dealt, engine: engine, timerEnabled: app.dareTimerEnabled)
                .id(dealt.id)
                .transition(.asymmetric(insertion: .scale(scale: 0.6).combined(with: .opacity),
                                        removal: .move(edge: .leading).combined(with: .opacity)))
        case .penalty(let text):
            PenaltyView(text: text, player: engine.current) { engine.finishPenalty() }
                .transition(.scale.combined(with: .opacity))
        case .hotSeat:
            HotSeatView(player: engine.current) { engine.finishHotSeat() }
                .transition(.scale.combined(with: .opacity))
        }
    }
}

// MARK: - Choose truth or dare

struct ChooseView: View {
    let engine: GameEngine
    let choose: (CardKind?) -> Void
    @State private var appear = false

    var body: some View {
        VStack(spacing: 26) {
            VStack(spacing: 10) {
                Text(engine.current.avatar)
                    .font(.system(size: 80))
                    .scaleEffect(appear ? 1 : 0.4)
                    .animation(.spring(response: 0.5, dampingFraction: 0.55), value: appear)
                Text(LF("game.turn", engine.current.name))
                    .font(.system(size: 34, weight: .black, design: .rounded))
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.6)
                if engine.mustDare {
                    Text(L("game.forcedDare"))
                        .font(.subheadline.weight(.bold))
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Theme.dare, in: Capsule())
                } else {
                    Text(L("game.choose")).foregroundStyle(.white.opacity(0.7))
                }
            }

            VStack(spacing: 14) {
                Button { choose(.truth) } label: {
                    Label(L("game.truth"), systemImage: "bubble.left.and.bubble.right.fill")
                }
                .buttonStyle(BigButtonStyle(gradient: Theme.truth))
                .disabled(engine.mustDare)
                .opacity(engine.mustDare ? 0.35 : 1)

                Button { choose(.dare) } label: {
                    Label(L("game.dare"), systemImage: "flame.fill")
                }
                .buttonStyle(BigButtonStyle(gradient: Theme.dare))

                Button { choose(nil) } label: {
                    Label(L("game.random"), systemImage: "dice.fill")
                        .font(.headline)
                        .foregroundStyle(.white.opacity(0.85))
                        .padding(.vertical, 10)
                }
            }
        }
        .onAppear { appear = true }
    }
}

// MARK: - Card

struct DealtCardView: View {
    let dealt: DealtCard
    let engine: GameEngine
    let timerEnabled: Bool
    @State private var flipped = false

    private var cardColors: [Color] {
        let levelColors: [Color] = dealt.card.level.colors
        if dealt.card.kind == .truth {
            return [Color(hex: 0x0EA5E9), Color(hex: 0x6366F1), levelColors[1]]
        }
        return [Color(hex: 0xF43F5E), levelColors[0], levelColors[1]]
    }

    var body: some View {
        VStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(dealt.card.kind.title.uppercased())
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .kerning(2)
                    Spacer()
                    Text("\(dealt.card.level.emoji) \(dealt.card.level.title)")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(.black.opacity(0.25), in: Capsule())
                }
                Text(LF("game.forPlayer", dealt.player.name))
                    .font(.subheadline.weight(.semibold))
                    .opacity(0.85)
                Text(dealt.text)
                    .font(.system(size: 27, weight: .bold, design: .rounded))
                    .fixedSize(horizontal: false, vertical: true)
                    .minimumScaleFactor(0.6)
                if let partner = dealt.partner {
                    HStack(spacing: 8) {
                        Text(partner.avatar)
                        Text(LF("game.with", partner.name)).font(.subheadline.weight(.bold))
                        Spacer()
                        Button { engine.swapPartner() } label: {
                            Label(L("game.swap"), systemImage: "arrow.left.arrow.right")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .background(.white.opacity(0.2), in: Capsule())
                        }
                    }
                }
                if dealt.card.kind == .dare && timerEnabled {
                    DareTimer()
                }
            }
            .foregroundStyle(.white)
            .padding(24)
            .frame(maxWidth: .infinity, minHeight: 320, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(LinearGradient(colors: cardColors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .shadow(color: dealt.card.level.colors[0].opacity(0.55), radius: 24, y: 10)
            )
            .rotation3DEffect(.degrees(flipped ? 0 : 90), axis: (x: 0, y: 1, z: 0))
            .onAppear {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.7)) { flipped = true }
            }

            HStack(spacing: 12) {
                Button { engine.chickenOut() } label: { Text(L("game.chicken")) }
                    .buttonStyle(BigButtonStyle(gradient: LinearGradient(colors: [Color.white.opacity(0.12), Color.white.opacity(0.08)], startPoint: .top, endPoint: .bottom)))
                Button { engine.complete() } label: { Text(L("game.done")) }
                    .buttonStyle(BigButtonStyle(gradient: Theme.fire))
            }

            HStack(spacing: 18) {
                Button { engine.complete(legendary: true) } label: {
                    Label(L("game.legendary"), systemImage: "star.fill")
                }
                .foregroundStyle(Theme.gold)
                Button { engine.reroll() } label: {
                    Label(LF("game.reroll", engine.currentRerolls), systemImage: "arrow.triangle.2.circlepath")
                }
                .disabled(engine.currentRerolls == 0)
                .foregroundStyle(.white.opacity(engine.currentRerolls == 0 ? 0.3 : 0.85))
            }
            .font(.subheadline.weight(.bold))
        }
    }
}

struct DareTimer: View {
    @State private var remaining = 60
    @State private var running = false
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Button {
            Haptics.tap()
            if remaining == 0 { remaining = 60 }
            running.toggle()
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    Circle().stroke(.white.opacity(0.25), lineWidth: 4)
                    Circle()
                        .trim(from: 0, to: CGFloat(remaining) / 60)
                        .stroke(.white, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 1), value: remaining)
                }
                .frame(width: 30, height: 30)
                Text(remaining == 0 ? L("game.timeUp") : (running ? "\(remaining)s" : L("game.startTimer")))
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(.black.opacity(0.25), in: Capsule())
        }
        .onReceive(ticker) { _ in
            guard running, remaining > 0 else { return }
            remaining -= 1
            if remaining <= 5 && remaining > 0 { Haptics.tap() }
            if remaining == 0 { running = false; Haptics.warning() }
        }
    }
}

// MARK: - Penalty & hot seat

struct PenaltyView: View {
    let text: String
    let player: Player
    let done: () -> Void

    var body: some View {
        VStack(spacing: 22) {
            Text("🐔").font(.system(size: 90))
            Text(LF("penalty.title", player.name))
                .font(.system(size: 28, weight: .black, design: .rounded))
                .multilineTextAlignment(.center)
            Text(text)
                .font(.title2.weight(.bold))
                .multilineTextAlignment(.center)
                .padding(24)
                .frame(maxWidth: .infinity)
                .glass(radius: 26)
            Text(L("penalty.noEscape")).font(.footnote).foregroundStyle(.white.opacity(0.6))
            Button(L("game.done")) { done() }
                .buttonStyle(BigButtonStyle(gradient: Theme.fire))
        }
    }
}

struct HotSeatView: View {
    let player: Player
    let done: () -> Void
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 22) {
            Text("🔥").font(.system(size: 90))
                .scaleEffect(pulse ? 1.15 : 0.9)
                .animation(.easeInOut(duration: 0.7).repeatForever(), value: pulse)
                .onAppear { pulse = true }
            Text(L("hotseat.title"))
                .font(.system(size: 36, weight: .black, design: .rounded))
                .foregroundStyle(Theme.fire)
            Text(LF("hotseat.body", player.name))
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
                .padding(22)
                .glass(radius: 24)
            Button(L("hotseat.done")) { done() }
                .buttonStyle(BigButtonStyle(gradient: Theme.fire))
        }
    }
}

// MARK: - Spin the bottle

struct SpinBottleView: View {
    let players: [Player]
    let target: () -> Player
    let landed: (Player) -> Void

    @State private var rotation: Double = 0
    @State private var spinning = false
    @State private var winner: Player?

    var body: some View {
        VStack(spacing: 30) {
            Text(spinning ? L("bottle.spinning") : L("bottle.tap"))
                .font(.system(size: 26, weight: .black, design: .rounded))
            GeometryReader { geo in
                let size = min(geo.size.width, geo.size.height)
                let radius = size / 2 - 34
                ZStack {
                    Circle().stroke(Theme.stroke, lineWidth: 2).frame(width: radius * 2, height: radius * 2)
                    ForEach(Array(players.enumerated()), id: \.element.id) { i, p in
                        let angle: CGFloat = CGFloat(i) / CGFloat(max(players.count, 1)) * 2 * .pi
                        VStack(spacing: 2) {
                            Text(p.avatar).font(.system(size: 28))
                            Text(p.name).font(.caption2.weight(.bold)).lineLimit(1)
                        }
                        .frame(width: 64)
                        .scaleEffect(winner?.id == p.id ? 1.35 : 1)
                        .offset(x: radius * sin(angle), y: -radius * cos(angle))
                        .animation(.spring, value: winner?.id)
                    }
                    BottleShape()
                        .rotationEffect(.degrees(rotation))
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .contentShape(Rectangle())
                .onTapGesture { spin() }
            }
            .frame(height: 340)
        }
    }

    private func spin() {
        guard !spinning, !players.isEmpty else { return }
        spinning = true
        winner = nil
        Haptics.heavy()
        let pick = target()
        let index = players.firstIndex(where: { $0.id == pick.id }) ?? 0
        let targetAngle = Double(index) / Double(players.count) * 360
        let current = rotation.truncatingRemainder(dividingBy: 360)
        let delta = (targetAngle - current + 360).truncatingRemainder(dividingBy: 360)
        withAnimation(.timingCurve(0.15, 0.75, 0.1, 1, duration: 3.2)) {
            rotation += 360 * 5 + delta
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.3) {
            winner = pick
            Haptics.success()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                spinning = false
                landed(pick)
            }
        }
    }
}

/// A simple bottle pointing up (neck = pointer).
struct BottleShape: View {
    var body: some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 4)
                .fill(Color(hex: 0xFDE68A))
                .frame(width: 14, height: 14)
            RoundedRectangle(cornerRadius: 6)
                .fill(LinearGradient(colors: [Color(hex: 0x34D399), Color(hex: 0x065F46)], startPoint: .leading, endPoint: .trailing))
                .frame(width: 18, height: 40)
            Capsule()
                .fill(LinearGradient(colors: [Color(hex: 0x34D399), Color(hex: 0x065F46)], startPoint: .leading, endPoint: .trailing))
                .frame(width: 50, height: 110)
                .overlay(
                    RoundedRectangle(cornerRadius: 4).fill(.white.opacity(0.85))
                        .frame(width: 34, height: 26)
                        .overlay(Text("T|D").font(.system(size: 10, weight: .black)).foregroundStyle(.black))
                )
        }
        .shadow(color: .black.opacity(0.5), radius: 10, y: 6)
        // Rotate around the bottle's center so the neck points outward.
        .frame(width: 60, height: 170)
    }
}

// MARK: - Scores & results

struct ScoreSheet: View {
    let engine: GameEngine
    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(engine.leaderboard.enumerated()), id: \.element.player.id) { i, entry in
                    HStack {
                        Text(i == 0 ? "👑" : "\(i + 1).").frame(width: 32)
                        Text(entry.player.avatar)
                        Text(entry.player.name).font(.headline)
                        Spacer()
                        Text("\(entry.score)").font(.title3.weight(.black)).monospacedDigit()
                    }
                    .listRowBackground(Theme.card)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(L("scores.title"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
    }
}

struct ResultsView: View {
    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @Environment(\.requestReview) private var requestReview
    let engine: GameEngine
    let close: () -> Void
    @State private var askNotifications = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 22) {
                    Text("🏆").font(.system(size: 90)).padding(.top, 40)
                    if let top = engine.leaderboard.first {
                        Text(LF("results.winner", top.player.name))
                            .font(.system(size: 32, weight: .black, design: .rounded))
                            .multilineTextAlignment(.center)
                    }
                    VStack(spacing: 8) {
                        ForEach(Array(engine.leaderboard.enumerated()), id: \.element.player.id) { i, entry in
                            HStack {
                                Text(i == 0 ? "👑" : "\(i + 1).").frame(width: 32)
                                Text(entry.player.avatar)
                                Text(entry.player.name).font(.headline)
                                Spacer()
                                Text("\(entry.score)").font(.title3.weight(.black)).monospacedDigit()
                            }
                            .padding(14)
                            .glass(radius: 16)
                        }
                    }
                    if let last = engine.leaderboard.last, engine.leaderboard.count > 1 {
                        Text(LF("results.loser", last.player.name))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.7))
                            .multilineTextAlignment(.center)
                    }

                    if askNotifications { notificationCard }

                    if !store.isPremium {
                        Button {
                            close()
                            let appState = app
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { appState.showPaywall(.heatingUp) }
                        } label: {
                            Text(L("results.unlock"))
                        }
                        .buttonStyle(BigButtonStyle(gradient: Theme.brand))
                    }

                    Button(L("results.close")) { close() }
                        .buttonStyle(BigButtonStyle(gradient: Theme.fire))
                }
                .padding(24)
            }
        }
        .onAppear(perform: finishGame)
    }

    private var notificationCard: some View {
        VStack(spacing: 12) {
            Text("🔔 " + L("notifPrompt.title")).font(.headline)
            Text(L("notifPrompt.body")).font(.subheadline).foregroundStyle(.white.opacity(0.75)).multilineTextAlignment(.center)
            HStack {
                Button(L("notifPrompt.no")) { askNotifications = false }
                    .foregroundStyle(.white.opacity(0.6))
                    .frame(maxWidth: .infinity)
                Button(L("notifPrompt.yes")) {
                    Task {
                        _ = await Notifier.requestPermission()
                        askNotifications = false
                    }
                }
                .fontWeight(.bold)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Theme.brand, in: Capsule())
            }
        }
        .padding(18)
        .glass()
    }

    private func finishGame() {
        app.gamesFinished += 1
        Notifier.scheduleComeback(players: engine.players,
                                  loserName: engine.leaderboard.count > 1 ? engine.leaderboard.last?.player.name : nil)
        if !app.notificationsAsked {
            app.notificationsAsked = true
            askNotifications = true
        }
        // Ask for a rating right after a fun game (peak-end rule).
        if app.gamesFinished == 2 || app.gamesFinished == 6 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { requestReview() }
        }
    }
}
