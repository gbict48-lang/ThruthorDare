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
    @State private var toast: PointsEvent?
    @State private var showFlirtyToast = false

    private var accent: Color {
        switch engine.phase {
        case .card(let d): return d.card.kind.color
        case .penalty: return Neon.dare
        case .hotSeat: return Neon.yellow
        default: return Neon.magenta
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            GameHeader(levelText: levelText, playerCount: engine.players.count, accent: accent,
                       onClose: { confirmEnd = true }, onScores: { showScores = true })

            RoundProgress(round: engine.round, maxRounds: engine.maxRounds, progress: engine.progress, accent: accent)

            if !store.isPremium && engine.levels.contains(.flirty) {
                FlirtyCounter(left: app.flirtyFreeLeftToday) { paywall = .flirtyLimit }
            }

            if engine.phase != .spinning && engine.phase != .finished {
                TurnLine(name: engine.current.name, avatar: engine.current.avatar, accent: accent)
            }

            if let text = engine.announcement, engine.phase == .choosing {
                AnnouncementBanner(text: text)
            }

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            controls
        }
        .padding(.horizontal, Neon.padding)
        .padding(.bottom, 8)
        .overlay(alignment: .top) {
            if let t = toast { PointsToast(event: t).padding(.top, 60).transition(.move(edge: .top).combined(with: .opacity)) }
        }
        .overlay(alignment: .bottom) {
            if showFlirtyToast {
                FlirtyOutToast(onUnlock: { showFlirtyToast = false; paywall = .flirtyLimit },
                               onClose: { withAnimation { showFlirtyToast = false } })
                    .padding(.horizontal, Neon.padding)
                    .padding(.bottom, 170)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .neonBackground(accent, Neon.violet)
        .sheet(isPresented: $showScores) { ScoreSheet(entries: engine.leaderboard, unit: L("unit.points")) }
        .fullScreenCover(isPresented: $showResults) {
            ResultsView(entries: engine.leaderboard, unit: L("unit.points"), awards: engine.awards,
                        players: engine.players) {
                showResults = false
                dismiss()
            }
        }
        .fullScreenCover(item: $paywall) { source in PaywallView(source: source) }
        .confirmationDialog(L("game.endConfirm"), isPresented: $confirmEnd, titleVisibility: .visible) {
            Button(L("game.endShowResults")) { engine.finish() }
            Button(L("game.endQuit"), role: .destructive) {
                Notifier.scheduleUnfinished(leader: engine.leaderboard.first.flatMap { $0.score > 0 ? $0.player.name : nil })
                dismiss()
            }
            Button(L("common.cancel"), role: .cancel) {}
        }
        .onChange(of: engine.cardsDealt) { _, count in
            if !store.isPremium && !softPaywallShown && count == AppConfig.softPaywallAfterCards {
                softPaywallShown = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    if !showScores && !confirmEnd && !showResults && engine.phase != .finished { paywall = .heatingUp }
                    else { softPaywallShown = false }
                }
            }
        }
        .onChange(of: engine.lastPoints) { _, event in
            guard let event else { return }
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { toast = event }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                if toast?.id == event.id { withAnimation { toast = nil } }
            }
        }
        .onChange(of: engine.flirtyRanOut) { _, out in
            if out && !store.isPremium { withAnimation(.spring) { showFlirtyToast = true } }
        }
        .onChange(of: engine.phase) { _, phase in
            if phase == .finished {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { showResults = true }
            }
        }
    }

    private var levelText: String {
        engine.levels.count == 1 ? "\(engine.levels[0].emoji) \(engine.levels[0].title)"
                                 : engine.levels.map(\.emoji).joined()
    }

    @ViewBuilder
    private var content: some View {
        switch engine.phase {
        case .spinning:
            SpinBottleView(players: engine.players, target: { engine.bottleTarget() }) { engine.bottleLanded(on: $0) }
        case .choosing:
            CardBack(mustDare: engine.mustDare, doubleActive: engine.doubleActive)
        case .card(let dealt):
            CardFront(dealt: dealt, doubleActive: engine.doubleActive, timerEnabled: app.dareTimerEnabled,
                      onSwap: { engine.swapPartner() })
                .id(dealt.id)
                .transition(.asymmetric(insertion: .modifier(active: FlipModifier(angle: -90), identity: FlipModifier(angle: 0)),
                                        removal: .opacity))
        case .penalty(let text):
            BigMessageCard(emoji: "🐔", title: LF("penalty.title", engine.current.name), text: text,
                           footnote: L("penalty.noEscape"), color: Neon.dare)
                .transition(.scale.combined(with: .opacity))
        case .hotSeat:
            BigMessageCard(emoji: "🔥", title: L("hotseat.title"), text: LF("hotseat.body", engine.current.name),
                           footnote: nil, color: Neon.yellow)
                .transition(.scale.combined(with: .opacity))
        case .finished:
            BigMessageCard(emoji: "🏁", title: L("game.finished"), text: L("game.finishedBody"), footnote: nil, color: Neon.yellow)
        }
    }

    @ViewBuilder
    private var controls: some View {
        switch engine.phase {
        case .spinning, .finished:
            EmptyView()
        case .choosing:
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    SmallAction(icon: "multiply.circle.fill",
                                text: engine.canDouble ? L("game.double") : L("game.doubleUsed"),
                                on: engine.doubleActive, color: Neon.yellow, enabled: engine.canDouble) { engine.toggleDouble() }
                    SmallAction(icon: "dice.fill", text: L("game.random"), on: false, color: Neon.violet, enabled: true) {
                        if !engine.chooseRandom() { paywall = .flirtyLimit }
                    }
                }
                HStack(spacing: 12) {
                    Button(L("game.truth")) { if !engine.choose(.truth) { paywall = .flirtyLimit } }
                        .buttonStyle(NeonButtonStyle(kind: .primary(Neon.truth), height: 64, fontSize: 20))
                        .disabled(engine.mustDare)
                    Button(L("game.dare")) { if !engine.choose(.dare) { paywall = .flirtyLimit } }
                        .buttonStyle(NeonButtonStyle(kind: .primary(Neon.dare), height: 64, fontSize: 20))
                }
            }
        case .card(let dealt):
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    SmallAction(icon: "arrow.triangle.2.circlepath",
                                text: engine.currentRerolls > 0 ? L("game.newCard") : L("game.newCardUsed"),
                                on: false, color: Neon.violet, enabled: engine.currentRerolls > 0) { engine.reroll() }
                    SmallAction(icon: "arrowshape.turn.up.right.fill", text: LF("game.pass", GameEngine.passCost),
                                on: false, color: Neon.violet, enabled: engine.canPass) { engine.passCard() }
                    ShareLink(item: "\(dealt.text)\n\n— \(AppConfig.appName) 🍾") {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(Neon.text)
                            .frame(width: 44, height: 44)
                            .background(Neon.raised, in: Circle())
                    }
                }
                Text(LF("verdict.question", dealt.player.name))
                    .font(AppFont.bold(12)).kerning(0.6).foregroundStyle(Neon.muted)
                    .lineLimit(1).minimumScaleFactor(0.7)
                HStack(spacing: 10) {
                    VerdictButton(emoji: "❌", text: L("verdict.fail"), points: "−1", color: Neon.raised, textColor: Neon.text) { engine.verdict(.fail) }
                    VerdictButton(emoji: "✅", text: L("verdict.pass"), points: nil, color: Neon.truth, textColor: Neon.ink) { engine.verdict(.pass) }
                    VerdictButton(emoji: "🔥", text: L("verdict.hype"), points: "+2", color: Neon.yellow, textColor: Neon.ink) { engine.verdict(.hype) }
                }
                Button { engine.chickenOut() } label: {
                    Text(L("game.chicken")).font(AppFont.bold(14)).foregroundStyle(Neon.muted)
                        .frame(maxWidth: .infinity, minHeight: 36)
                }
            }
        case .penalty:
            Button(L("penalty.done")) { engine.finishPenalty() }
                .buttonStyle(NeonButtonStyle(kind: .primary(Neon.dare), height: 64, fontSize: 18))
        case .hotSeat:
            Button(L("hotseat.done")) { engine.finishHotSeat() }
                .buttonStyle(NeonButtonStyle(kind: .primary(Neon.yellow), height: 64, fontSize: 20))
        }
    }
}

// MARK: - Progress, toasts, counters

struct RoundProgress: View {
    let round: Int
    let maxRounds: Int
    let progress: Double
    let accent: Color

    var body: some View {
        HStack(spacing: 10) {
            Text(maxRounds > 0 ? LF("game.roundOf", min(round, maxRounds), maxRounds) : LF("game.round", round))
                .font(AppFont.bold(12))
                .foregroundStyle(Neon.muted)
                .monospacedDigit()
                .fixedSize()
            if maxRounds > 0 {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Neon.raised)
                        Capsule().fill(accent).frame(width: max(8, geo.size.width * progress))
                            .animation(.spring, value: progress)
                    }
                }
                .frame(height: 8)
            }
        }
        .frame(height: 16)
    }
}

struct AnnouncementBanner: View {
    let text: String
    var body: some View {
        Text(text)
            .font(AppFont.display(13))
            .foregroundStyle(Neon.ink)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(Neon.yellow, in: Capsule())
            .neonGlow(Neon.yellow, opacity: 0.4)
            .transition(.scale.combined(with: .opacity))
    }
}

/// "+5 for Lois — Dare 2 · 🌶️ +2 · Hype +2"
struct PointsToast: View {
    let event: PointsEvent
    var body: some View {
        let positive = event.total >= 0
        VStack(spacing: 4) {
            Text("\(positive ? "+" : "")\(event.total)  \(event.player.avatar) \(event.player.name)")
                .font(AppFont.display(20))
                .foregroundStyle(Neon.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(event.parts.joined(separator: " · "))
                .font(AppFont.bold(12))
                .foregroundStyle(Neon.ink.opacity(0.75))
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .padding(.horizontal, 18).padding(.vertical, 12)
        .background(positive ? Neon.green : Neon.dare, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .neonGlow(positive ? Neon.green : Neon.dare, opacity: 0.5)
        .padding(.horizontal, 30)
        .allowsHitTesting(false)
    }
}

struct FlirtyCounter: View {
    let left: Int
    let onUnlock: () -> Void
    var body: some View {
        Button(action: onUnlock) {
            HStack(spacing: 8) {
                Text("😏")
                Text(left > 0 ? LF("flirty.left", left, AppConfig.freeFlirtyCardsPerDay) : L("flirty.none"))
                    .font(AppFont.bold(12))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                HStack(spacing: 3) {
                    ForEach(0..<AppConfig.freeFlirtyCardsPerDay, id: \.self) { i in
                        Circle().fill(i < left ? Neon.violet : Neon.border).frame(width: 8, height: 8)
                    }
                }
                Image(systemName: "lock.open.fill").font(.system(size: 11, weight: .bold)).foregroundStyle(Neon.yellow)
            }
            .foregroundStyle(Neon.text)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(Neon.surface, in: Capsule())
            .overlay(Capsule().stroke(Neon.violet.opacity(0.5), lineWidth: 1))
        }
        .buttonStyle(PressableStyle())
    }
}

struct FlirtyOutToast: View {
    let onUnlock: () -> Void
    let onClose: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("😏 " + L("flirty.outTitle")).font(AppFont.display(14)).foregroundStyle(Neon.text)
                Spacer()
                Button(action: onClose) { Image(systemName: "xmark").foregroundStyle(Neon.muted) }
            }
            Text(L("flirty.outBody")).font(AppFont.medium(13)).foregroundStyle(Neon.muted)
            Button(L("flirty.unlock"), action: onUnlock)
                .buttonStyle(NeonButtonStyle(kind: .primary(Neon.violet), height: 44, fontSize: 14))
        }
        .padding(16)
        .background(Neon.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Neon.violet, lineWidth: 2))
        .neonGlow(Neon.violet, opacity: 0.4)
    }
}

// MARK: - Shared game pieces

struct GameHeader: View {
    let levelText: String
    let playerCount: Int
    let accent: Color
    let onClose: () -> Void
    let onScores: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onClose) { IconCircle(systemName: "xmark") }
            Pill(text: levelText, color: accent, textColor: Neon.ink)
            Pill(text: "👥 \(playerCount)")
            Spacer(minLength: 0)
            Button(action: onScores) { IconCircle(systemName: "trophy.fill", tint: Neon.yellow) }
        }
        .padding(.top, 6)
    }
}

struct TurnLine: View {
    let name: String
    let avatar: String
    let accent: Color

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(L("game.turnOf")).font(AppFont.medium(18)).foregroundStyle(Neon.muted)
            Text("\(avatar) \(name)")
                .font(AppFont.black(28))
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Spacer(minLength: 0)
        }
        .animation(.easeInOut, value: name)
    }
}

struct SmallAction: View {
    let icon: String
    let text: String
    let on: Bool
    let color: Color
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(text, systemImage: icon)
                .font(AppFont.bold(13))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(on ? Neon.ink : Neon.text)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(on ? color : Neon.raised, in: Capsule())
        }
        .buttonStyle(PressableStyle())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
    }
}

struct VerdictButton: View {
    let emoji: String
    let text: String
    let points: String?
    let color: Color
    let textColor: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(emoji).font(.system(size: 22))
                Text(text).font(AppFont.display(12)).lineLimit(1).minimumScaleFactor(0.6)
                if let points { Text(points).font(AppFont.bold(11)).opacity(0.75) }
            }
            .foregroundStyle(textColor)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(color, in: RoundedRectangle(cornerRadius: Neon.buttonRadius, style: .continuous))
        }
        .buttonStyle(PressableStyle())
    }
}

struct FlipModifier: ViewModifier {
    let angle: Double
    func body(content: Content) -> some View {
        content.rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
    }
}

/// Face-down card: suspense before the choice.
struct CardBack: View {
    let mustDare: Bool
    let doubleActive: Bool
    @State private var float = false

    var body: some View {
        VStack(spacing: 18) {
            Text("🍾")
                .font(.system(size: 100))
                .rotationEffect(.degrees(float ? 6 : -6))
                .offset(y: float ? -8 : 0)
                .animation(.easeInOut(duration: 2).repeatForever(autoreverses: true), value: float)
            Text(AppConfig.appName.uppercased())
                .font(AppFont.display(16))
                .kerning(1.6)
                .foregroundStyle(Neon.text)
            if mustDare {
                Badge(text: L("game.forcedDare"), color: Neon.dare, textColor: Neon.ink)
            } else if doubleActive {
                Badge(text: L("game.doubleOn"), color: Neon.yellow)
            } else {
                Text(L("game.choose")).font(AppFont.medium(15)).foregroundStyle(Neon.muted)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Neon.raised, in: RoundedRectangle(cornerRadius: Neon.cardRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Neon.cardRadius, style: .continuous).stroke(Neon.border, lineWidth: 2))
        .onAppear { float = true }
    }
}

/// Face-up card in the truth/dare color.
struct CardFront: View {
    let dealt: DealtCard
    let doubleActive: Bool
    let timerEnabled: Bool
    let onSwap: () -> Void

    var body: some View {
        let color = dealt.card.kind.color
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 8) {
                Text(dealt.card.kind.title.uppercased())
                    .font(AppFont.display(15))
                    .kerning(1.5)
                    .foregroundStyle(Neon.text)
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(Neon.bg, in: Capsule())
                Spacer(minLength: 0)
                if dealt.lucky { Badge(text: "⭐ " + L("game.lucky"), color: Neon.yellow) }
                if doubleActive { Badge(text: "x2", color: Neon.yellow) }
                Text(dealt.card.level.emoji).font(.system(size: 22))
            }
            Text(dealt.text)
                .font(AppFont.bold(dealt.text.count > 120 ? 22 : 27))
                .foregroundStyle(Neon.ink)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            if let partner = dealt.partner {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(L("game.partnerLabel").uppercased()).font(AppFont.bold(10)).kerning(0.6).foregroundStyle(Neon.ink.opacity(0.6))
                        Text("\(partner.avatar) \(partner.name)").font(AppFont.bold(16)).foregroundStyle(Neon.ink).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Button(action: onSwap) {
                        Label(L("game.otherPartner"), systemImage: "person.2.fill")
                            .font(AppFont.bold(13))
                            .foregroundStyle(Neon.text)
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .background(Neon.bg, in: Capsule())
                    }
                }
            }
            if dealt.card.kind == .dare && timerEnabled { DareTimer() }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(alignment: .bottomTrailing) {
            ZStack(alignment: .bottomTrailing) {
                RoundedRectangle(cornerRadius: Neon.cardRadius, style: .continuous).fill(color)
                Text(dealt.card.kind == .truth ? "🤫" : "😈")
                    .font(.system(size: 160))
                    .opacity(0.16)
                    .rotationEffect(.degrees(-14))
                    .offset(x: 20, y: 20)
            }
            .clipShape(RoundedRectangle(cornerRadius: Neon.cardRadius, style: .continuous))
        }
        .overlay(alignment: .topTrailing) { Sparkles().padding(.top, 54).padding(.trailing, 18) }
        .neonGlow(color, opacity: 0.4)
    }
}

struct Sparkles: View {
    @State private var on = false
    var body: some View {
        ZStack(alignment: .topTrailing) {
            Image(systemName: "sparkle").font(.system(size: 20, weight: .bold)).offset(x: -18, y: 12)
            Image(systemName: "sparkle").font(.system(size: 12, weight: .bold))
        }
        .foregroundStyle(.white)
        .opacity(on ? 1 : 0.4)
        .scaleEffect(on ? 1 : 0.8)
        .animation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true), value: on)
        .onAppear { on = true }
        .allowsHitTesting(false)
    }
}

struct BigMessageCard: View {
    let emoji: String
    let title: String
    let text: String
    let footnote: String?
    let color: Color
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 16) {
            Text(emoji)
                .font(.system(size: 80))
                .scaleEffect(pulse ? 1.1 : 0.92)
                .animation(.easeInOut(duration: 0.8).repeatForever(), value: pulse)
                .onAppear { pulse = true }
            Text(title)
                .font(AppFont.display(22))
                .foregroundStyle(Neon.ink)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.6)
            Text(text)
                .font(AppFont.bold(20))
                .foregroundStyle(Neon.ink)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.6)
            if let footnote {
                Text(footnote).font(AppFont.medium(13)).foregroundStyle(Neon.ink.opacity(0.7)).multilineTextAlignment(.center)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(color, in: RoundedRectangle(cornerRadius: Neon.cardRadius, style: .continuous))
        .neonGlow(color, opacity: 0.4)
    }
}

struct DareTimer: View {
    @State private var remaining = 60
    @State private var running = false

    var body: some View {
        Button {
            Haptics.tap()
            if remaining == 0 { remaining = 60 }
            running.toggle()
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    Circle().stroke(Neon.ink.opacity(0.25), lineWidth: 4)
                    Circle()
                        .trim(from: 0, to: CGFloat(remaining) / 60)
                        .stroke(Neon.ink, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 1), value: remaining)
                }
                .frame(width: 26, height: 26)
                Text(remaining == 0 ? L("game.timeUp") : (running ? "\(remaining)s" : L("game.startTimer")))
                    .font(AppFont.bold(14))
                    .monospacedDigit()
                    .foregroundStyle(Neon.ink)
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(Neon.ink.opacity(0.12), in: Capsule())
        }
        .task(id: running) {
            while running && remaining > 0 {
                try? await Task.sleep(for: .seconds(1))
                guard running, !Task.isCancelled else { break }
                remaining -= 1
                if remaining <= 5 && remaining > 0 { Haptics.tap() }
                if remaining == 0 { running = false; Haptics.warning() }
            }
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
        VStack(spacing: 16) {
            Text(spinning ? L("bottle.spinning") : L("bottle.tap"))
                .font(AppFont.display(20))
                .foregroundStyle(Neon.text)
            GeometryReader { geo in
                let size = min(geo.size.width, geo.size.height)
                let radius = max(60, size / 2 - 40)
                ZStack {
                    Circle().stroke(Neon.border, lineWidth: 2).frame(width: radius * 2, height: radius * 2)
                    ForEach(Array(players.enumerated()), id: \.element.id) { i, p in
                        let angle: CGFloat = CGFloat(i) / CGFloat(max(players.count, 1)) * 2 * .pi
                        VStack(spacing: 2) {
                            Text(p.avatar).font(.system(size: 26))
                            Text(p.name).font(AppFont.bold(11)).foregroundStyle(Neon.text).lineLimit(1)
                        }
                        .frame(width: 64)
                        .padding(4)
                        .background(winner?.id == p.id ? Neon.magenta : Color.clear, in: RoundedRectangle(cornerRadius: 12))
                        .scaleEffect(winner?.id == p.id ? 1.25 : 1)
                        .offset(x: radius * sin(angle), y: -radius * cos(angle))
                        .animation(.spring, value: winner?.id)
                    }
                    BottleShape().rotationEffect(.degrees(rotation))
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .contentShape(Rectangle())
                .onTapGesture { spin() }
            }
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
        withAnimation(.timingCurve(0.12, 0.7, 0.1, 1, duration: 3.2)) {
            rotation += 360 * Double(Int.random(in: 3...5)) + delta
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

struct BottleShape: View {
    var body: some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 4).fill(Neon.yellow).frame(width: 14, height: 14)
            RoundedRectangle(cornerRadius: 6).fill(Neon.truth).frame(width: 18, height: 38)
            Capsule()
                .fill(Neon.truth)
                .frame(width: 48, height: 104)
                .overlay(
                    RoundedRectangle(cornerRadius: 6).fill(Neon.bg)
                        .frame(width: 32, height: 24)
                        .overlay(Text("T|D").font(AppFont.display(9)).foregroundStyle(Neon.text))
                )
        }
        .neonGlow(Neon.truth, opacity: 0.5)
        .frame(width: 60, height: 160)
    }
}

// MARK: - Scores & results

struct ScoreSheet: View {
    let entries: [ScoreEntry]
    let unit: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Capsule().fill(Neon.border).frame(width: 40, height: 4).frame(maxWidth: .infinity).padding(.top, 10)
            Text(L("scores.title")).font(AppFont.display(22)).foregroundStyle(Neon.text)
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { i, e in
                        ScoreRow(rank: i, entry: e, unit: unit)
                    }
                }
            }
        }
        .padding(.horizontal, Neon.padding)
        .background(Neon.surface.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationCornerRadius(28)
    }
}

struct ScoreRow: View {
    let rank: Int
    let entry: ScoreEntry
    var unit: String = ""
    var body: some View {
        HStack(spacing: 12) {
            Text(rank == 0 ? "👑" : "\(rank + 1)")
                .font(AppFont.display(15))
                .foregroundStyle(Neon.muted)
                .frame(width: 30)
            Text(entry.player.avatar).font(.system(size: 24))
            Text(entry.player.name).font(AppFont.bold(16)).foregroundStyle(Neon.text).lineLimit(1)
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 0) {
                Text("\(entry.score)").font(AppFont.display(18)).foregroundStyle(Neon.yellow).monospacedDigit()
                if !unit.isEmpty { Text(unit).font(AppFont.medium(10)).foregroundStyle(Neon.muted) }
            }
        }
        .padding(12)
        .background(Neon.raised, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct ResultsView: View {
    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @Environment(\.requestReview) private var requestReview
    let entries: [ScoreEntry]
    let unit: String
    let awards: [(emoji: String, key: String, player: Player)]
    let players: [Player]
    let close: () -> Void
    @State private var shareImage: Image?

    var body: some View {
        ZStack {
            ScrollView {
                VStack(spacing: 18) {
                    PodiumView(entries: entries).padding(.top, 30)

                    // Share is the first action: the podium as an image for the group chat.
                    if let img = shareImage {
                        ShareLink(item: img, preview: SharePreview(L("results.shareTitle"), image: img)) {
                            Label(L("results.share"), systemImage: "camera.fill")
                        }
                        .buttonStyle(NeonButtonStyle(kind: .primary(Neon.truth), height: 52, fontSize: 15))
                    }

                    if !awards.isEmpty {
                        VStack(spacing: 8) {
                            ForEach(awards.indices, id: \.self) { i in
                                let a = awards[i]
                                HStack(spacing: 12) {
                                    Text(a.emoji).font(.system(size: 28))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(L(a.key)).font(AppFont.display(13)).foregroundStyle(Neon.text)
                                        Text("\(a.player.avatar) \(a.player.name)").font(AppFont.medium(14)).foregroundStyle(Neon.muted)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(12)
                                .background(Neon.raised, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            }
                        }
                    }

                    VStack(spacing: 8) {
                        ForEach(Array(entries.enumerated()), id: \.element.id) { i, e in ScoreRow(rank: i, entry: e, unit: unit) }
                    }

                    if let last = entries.last, entries.count > 1 {
                        Text(LF("results.loser", last.player.name))
                            .font(AppFont.medium(14))
                            .foregroundStyle(Neon.muted)
                            .multilineTextAlignment(.center)
                    }

                    if !store.isPremium {
                        Button {
                            close()
                            let appState = app
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { appState.showPaywall(.heatingUp) }
                        } label: {
                            Text(L("results.unlock"))
                                .font(AppFont.display(14))
                                .multilineTextAlignment(.center)
                                .foregroundStyle(Neon.ink)
                                .padding(.horizontal, 16)
                                .frame(maxWidth: .infinity, minHeight: 56)
                                .background(Neon.yellow, in: RoundedRectangle(cornerRadius: Neon.buttonRadius, style: .continuous))
                        }
                        .buttonStyle(PressableStyle())
                    }

                    Button(L("results.playAgain")) { close() }
                        .buttonStyle(NeonButtonStyle(kind: .primary(Neon.magenta), height: 64, fontSize: 20))
                }
                .padding(.horizontal, Neon.padding)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            ConfettiView()
        }
        .neonBackground(Neon.yellow, Neon.magenta)
        .onAppear(perform: finishGame)
    }

    @MainActor
    private func renderShareImage() {
        let card = ShareResultCard(entries: entries, unit: unit, awards: awards)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        if let ui = renderer.uiImage { shareImage = Image(uiImage: ui) }
    }

    private func finishGame() {
        app.gamesFinished += 1
        Usage.gameFinished()
        Notifier.scheduleAfterGame(players: players, loserName: entries.count > 1 ? entries.last?.player.name : nil)
        renderShareImage()
        if app.gamesFinished == 2 || app.gamesFinished == 6 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { requestReview() }
        }
    }
}

struct PodiumView: View {
    let entries: [ScoreEntry]
    var body: some View {
        let top = Array(entries.prefix(3))
        let order = top.count == 3 ? [top[1], top[0], top[2]] : top
        VStack(spacing: 12) {
            if let w = entries.first {
                Text(LF("results.winner", w.player.name))
                    .font(AppFont.black(26))
                    .foregroundStyle(Neon.text)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.6)
            }
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(order) { e in
                    let rank = entries.firstIndex(where: { $0.id == e.id }) ?? 0
                    VStack(spacing: 6) {
                        Text(rank == 0 ? "👑" : e.player.avatar).font(.system(size: rank == 0 ? 40 : 30))
                        Text(e.player.name).font(AppFont.bold(13)).foregroundStyle(Neon.text).lineLimit(1)
                        Text("\(rank + 1)")
                            .font(AppFont.black(24))
                            .foregroundStyle(Neon.ink)
                            .frame(maxWidth: .infinity)
                            .frame(height: rank == 0 ? 110 : rank == 1 ? 80 : 60)
                            .background(rank == 0 ? Neon.yellow : rank == 1 ? Neon.truth : Neon.violet,
                                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

/// Rendered to an image for sharing in group chats (free marketing).
struct ShareResultCard: View {
    let entries: [ScoreEntry]
    let unit: String
    let awards: [(emoji: String, key: String, player: Player)]

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 8) {
                Image(systemName: "flame.fill").foregroundStyle(Neon.magenta)
                Text(AppConfig.appName.uppercased()).font(AppFont.bold(13)).kerning(1.7).foregroundStyle(Neon.muted)
            }
            PodiumView(entries: entries)
            VStack(spacing: 6) {
                ForEach(Array(entries.prefix(6).enumerated()), id: \.element.id) { i, e in ScoreRow(rank: i, entry: e, unit: unit) }
            }
            if !awards.isEmpty {
                HStack(spacing: 8) {
                    ForEach(awards.indices, id: \.self) { i in
                        VStack(spacing: 2) {
                            Text(awards[i].emoji).font(.system(size: 22))
                            Text(awards[i].player.name).font(AppFont.bold(11)).foregroundStyle(Neon.text).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .padding(24)
        .frame(width: 390)
        .background(NeonBackdrop(a: Neon.yellow, b: Neon.magenta))
    }
}
