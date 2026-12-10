import SwiftUI

struct HomeView: View {
    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @State private var showSettings = false
    @State private var path: [GameKind] = []
    @State private var float = false

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    brandRow
                    Text(L("home.hero"))
                        .font(AppFont.display(30))
                        .foregroundStyle(Neon.text)
                        .padding(.top, 6)
                    Text(L("home.subtitle"))
                        .font(AppFont.body(15))
                        .foregroundStyle(Neon.muted)
                        .padding(.bottom, 8)

                    ForEach(GameKind.allCases) { kind in
                        Button {
                            Haptics.tap()
                            path.append(kind)
                        } label: {
                            GameKindCard(kind: kind, float: float)
                        }
                        .buttonStyle(PressableStyle())
                    }

                    if !store.isPremium { premiumBanner.padding(.top, 8) }
                }
                .padding(.horizontal, Neon.padding)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .neonBackground()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: GameKind.self) { kind in
                SetupView(kind: kind)
            }
            .onAppear { float = true }
        }
        .sheet(isPresented: $showSettings, onDismiss: {
            if let s = app.pendingPaywall { app.pendingPaywall = nil; app.showPaywall(s) }
        }) { SettingsView() }
    }

    private var brandRow: some View {
        HStack(spacing: 10) {
            Image(systemName: "flame.fill")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(Neon.magenta)
                .neonGlow(Neon.magenta)
            Text(AppConfig.appName.uppercased())
                .font(AppFont.bold(13))
                .kerning(1.7)
                .foregroundStyle(Neon.muted)
            Spacer()
            if !store.isPremium {
                Button { app.showPaywall(.home) } label: { IconCircle(systemName: "crown.fill", tint: Neon.yellow) }
            }
            Button { showSettings = true } label: { IconCircle(systemName: "gearshape.fill") }
        }
        .padding(.top, 8)
    }

    private var premiumBanner: some View {
        Button { app.showPaywall(.home) } label: {
            HStack(spacing: 14) {
                Text("🌶️").font(.system(size: 34))
                VStack(alignment: .leading, spacing: 3) {
                    Text(store.isEligibleForTrial ? L("home.banner.trial") : L("home.banner.unlock"))
                        .font(AppFont.display(15))
                        .foregroundStyle(Neon.text)
                    Text(L("home.banner.sub"))
                        .font(AppFont.medium(13))
                        .foregroundStyle(Neon.muted)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(Neon.yellow)
            }
            .padding(16)
            .background(Neon.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Neon.yellow.opacity(0.6), lineWidth: 2))
            .neonGlow(Neon.yellow, opacity: 0.2)
        }
        .buttonStyle(PressableStyle())
    }
}

/// Full-accent game card with a big tilted "sticker" on the right.
struct GameKindCard: View {
    let kind: GameKind
    let float: Bool

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text(kind.title)
                    .font(AppFont.display(20))
                    .foregroundStyle(Neon.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                Text(kind.subtitle)
                    .font(AppFont.medium(14))
                    .foregroundStyle(Neon.ink.opacity(0.75))
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(kind.emoji)
                .font(.system(size: 64))
                .rotationEffect(.degrees(float ? -8 : 6))
                .offset(y: float ? -6 : 2)
                .animation(.easeInOut(duration: 2).repeatForever(autoreverses: true), value: float)
                .frame(width: 92)
        }
        .padding(.leading, 20)
        .padding(.trailing, 12)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity, minHeight: 112)
        .background(kind.accent, in: RoundedRectangle(cornerRadius: Neon.cardRadius, style: .continuous))
        .neonGlow(kind.accent, opacity: 0.4)
    }
}

// MARK: - Setup: levels + players + mode

struct SetupView: View {
    let kind: GameKind
    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var showPlayers = false
    @State private var playing = false
    @State private var pendingAdultLevel: Level?

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    playersSection
                    levelsSection
                    lengthSection
                    if kind == .truthOrDare { modeSection }
                }
                .padding(.horizontal, Neon.padding)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)

            Button(L("home.start")) {
                Haptics.heavy()
                Usage.gameStarted(kind: kind, levels: Array(usableLevels), players: app.players)
                playing = true
            }
            .buttonStyle(NeonButtonStyle(kind: .primary(kind.accent), height: 64, fontSize: 20))
            .disabled(!canStart)
            .padding(.horizontal, Neon.padding)
            .padding(.vertical, 12)
        }
        .neonBackground(kind.accent, Neon.violet)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showPlayers) { PlayersSheet() }
        .fullScreenCover(isPresented: $playing) {
            switch kind {
            case .truthOrDare: GameView(engine: makeEngine())
            default: PartyGameView(engine: makePartyEngine())
            }
        }
        .alert(L("age.title"), isPresented: Binding(get: { pendingAdultLevel != nil },
                                                   set: { if !$0 { pendingAdultLevel = nil } })) {
            Button(L("age.confirm")) {
                app.isAdultConfirmed = true
                if let l = pendingAdultLevel { toggle(l) }
                pendingAdultLevel = nil
            }
            Button(L("age.deny"), role: .cancel) { pendingAdultLevel = nil }
        } message: {
            Text(L("age.message"))
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button { dismiss() } label: { IconCircle(systemName: "chevron.left") }
            Text(kind.title)
                .font(AppFont.display(16))
                .foregroundStyle(Neon.text)
                .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, Neon.padding)
        .padding(.vertical, 8)
    }

    private var playersSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionTitle(LF("home.players", app.players.count))
                Spacer()
                Button(L("home.editPlayers")) { showPlayers = true }
                    .font(AppFont.bold(14))
                    .foregroundStyle(kind.accent)
            }
            if app.players.isEmpty {
                Button { showPlayers = true } label: {
                    Label(L("players.add"), systemImage: "person.badge.plus")
                }
                .buttonStyle(NeonButtonStyle(kind: .ghost, height: 52, fontSize: 15))
            } else {
                Button { showPlayers = true } label: { PlayerChips(players: app.players) }
                    .buttonStyle(PressableStyle())
            }
        }
    }

    private var levelsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(L("home.levels"))
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(Level.allCases) { level in
                    LevelTile(level: level,
                              selected: app.selectedLevels.contains(level),
                              locked: isLocked(level),
                              freeBadge: freeBadge(level))
                        .onTapGesture { tap(level) }
                }
            }
        }
    }

    private var modeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(L("home.mode"))
            HStack(spacing: 12) {
                ForEach(GameMode.allCases) { m in
                    Button {
                        Haptics.tap()
                        app.mode = m
                    } label: {
                        Label(m.title, systemImage: m.icon)
                            .font(AppFont.bold(14))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .foregroundStyle(app.mode == m ? Neon.ink : Neon.text)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(app.mode == m ? kind.accent : Neon.raised, in: Capsule())
                    }
                    .buttonStyle(PressableStyle())
                }
            }
        }
    }

    private var lengthSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(L("home.length"))
            HStack(spacing: 8) {
                ForEach(GameLength.allCases) { len in
                    Button {
                        Haptics.tap()
                        app.gameLength = len
                    } label: {
                        VStack(spacing: 2) {
                            Text(len == .endless ? "∞" : "\(len.rounds)").font(AppFont.display(16))
                            Text(len.title).font(AppFont.bold(11)).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .foregroundStyle(app.gameLength == len ? Neon.ink : Neon.text)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(app.gameLength == len ? kind.accent : Neon.raised,
                                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(PressableStyle())
                }
            }
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text.uppercased()).font(AppFont.bold(12)).kerning(0.8).foregroundStyle(Neon.muted)
    }

    // MARK: Logic

    private var canStart: Bool { app.players.count >= 2 && !app.selectedLevels.isEmpty }

    private func isLocked(_ level: Level) -> Bool {
        guard level.isPremium, !store.isPremium else { return false }
        if level == .flirty { return app.flirtyFreeLeftToday == 0 }
        return true
    }

    private func freeBadge(_ level: Level) -> String? {
        guard level == .flirty, !store.isPremium, app.flirtyFreeLeftToday > 0 else { return nil }
        return LF("home.freeToday", app.flirtyFreeLeftToday)
    }

    private func tap(_ level: Level) {
        if isLocked(level) {
            app.showPaywall(level == .flirty ? .flirtyLimit : .lockedLevel)
            return
        }
        if level.isAdult && !app.isAdultConfirmed && !app.selectedLevels.contains(level) {
            pendingAdultLevel = level
            return
        }
        toggle(level)
    }

    private func toggle(_ level: Level) {
        Haptics.tap()
        if app.selectedLevels.contains(level) {
            if app.selectedLevels.count > 1 { app.selectedLevels.remove(level) }
        } else {
            app.selectedLevels.insert(level)
        }
    }

    private var usableLevels: Set<Level> {
        let levels = app.selectedLevels.filter { !isLocked($0) }
        return levels.isEmpty ? [.chill] : levels
    }

    private func gate() -> (canUse: @MainActor (Level) -> Bool, onUse: @MainActor (Level) -> Void) {
        let store = store
        let appState = app
        return ({ level in
            if !level.isPremium || store.isPremium { return true }
            return level == .flirty && appState.flirtyFreeLeftToday > 0
        }, { level in
            if level == .flirty && !store.isPremium { appState.consumeFlirtyFree() }
        })
    }

    private func makeEngine() -> GameEngine {
        let engine = GameEngine(players: app.players, levels: usableLevels, mode: app.mode,
                                customCards: store.isPremium ? app.customCards : [],
                                maxRounds: app.gameLength.rounds)
        let g = gate()
        engine.canUse = g.canUse
        engine.onUse = g.onUse
        return engine
    }

    private func makePartyEngine() -> PartyEngine {
        let engine = PartyEngine(kind: kind, players: app.players, levels: usableLevels,
                                 maxRounds: app.gameLength.rounds)
        let g = gate()
        engine.canUse = g.canUse
        engine.onUse = g.onUse
        return engine
    }
}

struct LevelTile: View {
    let level: Level
    let selected: Bool
    let locked: Bool
    let freeBadge: String?

    var body: some View {
        VStack(spacing: 8) {
            Text(level.emoji).font(.system(size: 46))
            Text(level.title)
                .font(AppFont.display(15))
                .foregroundStyle(Neon.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Flames(count: level.flames, lit: Neon.ink)
        }
        .padding(.vertical, 18)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, minHeight: 150)
        .background(level.accent, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            if locked {
                ZStack {
                    RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Neon.veil)
                    Image(systemName: "lock.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Neon.yellow)
                        .frame(width: 44, height: 44)
                        .background(Neon.bg, in: Circle())
                }
            }
        }
        .overlay(alignment: .topLeading) {
            if let badge = freeBadge {
                Badge(text: badge).padding(10)
            } else if level.isAdult {
                Badge(text: "18+", color: Neon.bg, textColor: Neon.text).padding(10)
            }
        }
        .overlay(alignment: .topTrailing) {
            if selected && !locked {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(Neon.ink)
                    .padding(10)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(selected && !locked ? Color.white : Color.clear, lineWidth: 3)
        )
        .opacity(selected || locked ? 1 : 0.55)
        .neonGlow(level.accent, opacity: selected ? 0.45 : 0)
        .scaleEffect(selected ? 1 : 0.97)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: selected)
    }
}
