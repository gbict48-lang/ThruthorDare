import SwiftUI

/// Never Have I Ever (tap everyone who HAS → finger down, 5 lives)
/// and Who's Most Likely To (3-2-1 countdown, everyone points, tap the winner → penalty).
struct PartyGameView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var engine: PartyEngine

    @State private var countdown: Int?
    @State private var revealed = false
    @State private var showResults = false
    @State private var showScores = false
    @State private var confirmEnd = false
    @State private var paywall: PaywallSource?
    @State private var softPaywallShown = false

    private var accent: Color { engine.kind.accent }
    private var isNHIE: Bool { engine.kind == .neverHaveIEver }

    var body: some View {
        ZStack {
            VStack(spacing: 14) {
                GameHeader(levelText: levelText, playerCount: engine.players.count, accent: accent,
                           onClose: { confirmEnd = true }, onScores: { showScores = true })
                RoundProgress(round: max(1, engine.round), maxRounds: engine.maxRounds, progress: engine.progress, accent: accent)
                if !engine.justOut.isEmpty {
                    AnnouncementBanner(text: LF("never.out", engine.justOut.map(\.name).joined(separator: ", ")))
                } else if engine.isLastRound {
                    AnnouncementBanner(text: L("announce.lastRound"))
                }

                cardArea
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                if engine.card != nil { playerPicker }

                controls
            }
            .padding(.horizontal, Neon.padding)
            .padding(.bottom, 8)

            if let n = countdown { countdownOverlay(n) }
        }
        .neonBackground(accent, Neon.magenta)
        .sheet(isPresented: $showScores) { ScoreSheet(entries: engine.leaderboard, unit: unit) }
        .fullScreenCover(isPresented: $showResults) {
            ResultsView(entries: engine.leaderboard, unit: unit, awards: [], players: engine.players) {
                showResults = false
                dismiss()
            }
        }
        .fullScreenCover(item: $paywall) { PaywallView(source: $0) }
        .confirmationDialog(L("game.endConfirm"), isPresented: $confirmEnd, titleVisibility: .visible) {
            Button(L("game.endShowResults")) { engine.finish() }
            Button(L("game.endQuit"), role: .destructive) {
                Notifier.scheduleUnfinished(leader: nil)
                dismiss()
            }
            Button(L("common.cancel"), role: .cancel) {}
        }
        .onAppear { if engine.card == nil { draw() } }
        .onChange(of: engine.finished) { _, done in
            if done { DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { showResults = true } }
        }
    }

    private var unit: String { isNHIE ? L("unit.fingers") : L("unit.picked") }

    private var levelText: String {
        engine.levels.count == 1 ? "\(engine.levels[0].emoji) \(engine.levels[0].title)" : engine.levels.map(\.emoji).joined()
    }

    // MARK: Card

    @ViewBuilder
    private var cardArea: some View {
        if let card = engine.card {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(engine.kind.title.uppercased())
                        .font(AppFont.display(13))
                        .kerning(1.3)
                        .foregroundStyle(Neon.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 14).padding(.vertical, 6)
                        .background(Neon.bg, in: Capsule())
                    Spacer(minLength: 0)
                    Text(card.level.emoji).font(.system(size: 22))
                }
                Text(engine.cardText)
                    .font(AppFont.bold(engine.cardText.count > 110 ? 23 : 28))
                    .foregroundStyle(Neon.ink)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                if let pen = engine.lastPenalty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(LF("likely.penaltyFor", pen.player.name)).font(AppFont.display(13)).foregroundStyle(Neon.ink)
                        Text(pen.text).font(AppFont.bold(15)).foregroundStyle(Neon.ink)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Neon.ink.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(accent, in: RoundedRectangle(cornerRadius: Neon.cardRadius, style: .continuous))
            .overlay(alignment: .topTrailing) { Sparkles().padding(.top, 54).padding(.trailing, 18) }
            .neonGlow(accent, opacity: 0.4)
            .id(card.id)
            .transition(.asymmetric(insertion: .modifier(active: FlipModifier(angle: -90), identity: FlipModifier(angle: 0)),
                                    removal: .opacity))
        } else {
            CardBack(mustDare: false, doubleActive: false)
        }
    }

    // MARK: Player picker

    private var playerPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(isNHIE ? L("never.whoHas") : L("likely.whoWon"))
                .font(AppFont.bold(12)).kerning(0.8).foregroundStyle(Neon.muted)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(engine.players) { p in
                        let on = engine.selected.contains(p.id)
                        Button { engine.toggle(p) } label: {
                            VStack(spacing: 2) {
                                Text(p.avatar).font(.system(size: 22))
                                Text(p.name).font(AppFont.bold(12)).lineLimit(1)
                                if isNHIE {
                                    if engine.isOut(p) {
                                        Text(L("never.outShort")).font(AppFont.display(10))
                                    } else {
                                        Text(String(repeating: "✋", count: max(0, engine.livesLeft(p))))
                                            .font(.system(size: 8))
                                            .lineLimit(1)
                                    }
                                } else {
                                    Text("\(engine.marks[p.id] ?? 0)").font(AppFont.display(11))
                                }
                            }
                            .foregroundStyle(on ? Neon.ink : Neon.text)
                            .frame(width: 74, height: 78)
                            .background(on ? accent : Neon.raised, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .opacity(engine.isOut(p) ? 0.4 : 1)
                        }
                        .buttonStyle(PressableStyle())
                        .disabled(engine.isOut(p))
                    }
                }
            }
            .disabled(engine.kind == .mostLikely && !revealed)
        }
    }

    // MARK: Controls

    @ViewBuilder
    private var controls: some View {
        if engine.kind == .mostLikely && !revealed && engine.card != nil {
            Button(L("likely.countdown")) { startCountdown() }
                .buttonStyle(NeonButtonStyle(kind: .primary(accent), height: 64, fontSize: 20))
        } else {
            Button(L("party.next")) {
                guard !revealedPenaltyPending else { return }
                engine.commit()
                if engine.kind == .mostLikely && engine.lastPenalty != nil {
                    // Show the penalty a moment on the card, then continue on next tap.
                    revealedPenaltyPending = true
                } else {
                    draw()
                }
            }
            .buttonStyle(NeonButtonStyle(kind: .primary(accent), height: 64, fontSize: 20))
            .disabled(engine.kind == .mostLikely && engine.selected.isEmpty && !revealedPenaltyPending)
            .onChange(of: revealedPenaltyPending) { _, pending in
                if pending {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                        revealedPenaltyPending = false
                        guard !engine.finished else { return }
                        draw()
                    }
                }
            }
        }
    }

    @State private var revealedPenaltyPending = false

    private func draw() {
        revealed = false
        if !engine.next() {
            paywall = .flirtyLimit
            return
        }
        if !store.isPremium && !softPaywallShown && engine.round == AppConfig.softPaywallAfterCards {
            softPaywallShown = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                if !showScores && !confirmEnd && !showResults && !engine.finished { paywall = .heatingUp }
                else { softPaywallShown = false }
            }
        }
    }

    // MARK: Countdown (Most Likely To)

    private func startCountdown() {
        countdown = 3
        Haptics.tap()
        tick()
    }

    private func tick() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            guard let n = countdown else { return }
            if n > 1 {
                withAnimation(.spring(response: 0.3)) { countdown = n - 1 }
                Haptics.tap()
                tick()
            } else if n == 1 {
                withAnimation(.spring(response: 0.3)) { countdown = 0 }
                Haptics.heavy()
                tick()
            } else {
                withAnimation { countdown = nil; revealed = true }
            }
        }
    }

    private func countdownOverlay(_ n: Int) -> some View {
        ZStack {
            Neon.bg.opacity(0.88).ignoresSafeArea()
            VStack(spacing: 16) {
                if n > 0 {
                    Text("\(n)")
                        .font(AppFont.black(150))
                        .foregroundStyle(Neon.yellow)
                        .shadow(color: Neon.yellow.opacity(0.6), radius: 30)
                        .id(n)
                        .transition(.scale(scale: 0.4).combined(with: .opacity))
                } else {
                    Text(L("likely.point"))
                        .font(AppFont.black(48))
                        .foregroundStyle(Neon.yellow)
                        .shadow(color: Neon.yellow.opacity(0.6), radius: 30)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.5)
                        .transition(.scale(scale: 0.4).combined(with: .opacity))
                }
                Text(engine.cardText)
                    .font(AppFont.bold(18))
                    .foregroundStyle(Neon.text)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 30)
            }
        }
    }
}
