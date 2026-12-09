import SwiftUI

struct HomeView: View {
    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @State private var showPlayers = false
    @State private var showSettings = false
    @State private var playing = false
    @State private var pendingAdultLevel: Level?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                if !store.isPremium { trialBanner }
                playersStrip
                levelsGrid
                modePicker
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 120)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) { startButton }
        .sheet(isPresented: $showPlayers) {
            NavigationStack {
                PlayersEditorList()
                    .padding(.top, 12)
                    .background(Theme.background.ignoresSafeArea())
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(L("common.done")) { showPlayers = false }.fontWeight(.bold)
                        }
                    }
            }
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .fullScreenCover(isPresented: $playing) {
            GameView(engine: makeEngine())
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

    // MARK: Sections

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(AppConfig.appName)
                    .font(.system(size: 34, weight: .black, design: .rounded))
                    .foregroundStyle(Theme.brand)
                Text(L("home.subtitle"))
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.6))
            }
            Spacer()
            if !store.isPremium {
                Button { app.showPaywall(.home) } label: {
                    Image(systemName: "crown.fill")
                        .font(.title3)
                        .foregroundStyle(Theme.gold)
                        .frame(width: 44, height: 44)
                        .glass(radius: 22)
                }
            }
            Button { showSettings = true } label: {
                Image(systemName: "gearshape.fill")
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .glass(radius: 22)
            }
        }
        .padding(.top, 8)
    }

    private var trialBanner: some View {
        Button { app.showPaywall(.home) } label: {
            HStack(spacing: 14) {
                Text("🌶️").font(.system(size: 36))
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.isEligibleForTrial ? L("home.banner.trial") : L("home.banner.unlock"))
                        .font(.headline)
                    Text(L("home.banner.sub"))
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.85))
                }
                Spacer()
                Image(systemName: "chevron.right.circle.fill").font(.title2)
            }
            .foregroundStyle(.white)
            .padding(16)
            .background(Theme.fire, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: Color(hex: 0xDD2476).opacity(0.5), radius: 16, y: 6)
        }
        .buttonStyle(PressableStyle())
    }

    private var playersStrip: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(LF("home.players", app.players.count)).font(.headline)
                Spacer()
                Button(L("home.editPlayers")) { showPlayers = true }.font(.subheadline.weight(.semibold))
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(app.players) { p in
                        VStack(spacing: 4) {
                            Text(p.avatar)
                                .font(.system(size: 28))
                                .frame(width: 56, height: 56)
                                .background(Circle().fill(Theme.brand).opacity(0.45))
                            Text(p.name).font(.caption.weight(.semibold)).lineLimit(1)
                        }
                        .frame(width: 66)
                    }
                    Button { showPlayers = true } label: {
                        Image(systemName: "plus")
                            .font(.title2.weight(.bold))
                            .frame(width: 56, height: 56)
                            .glass(radius: 28)
                    }
                    .foregroundStyle(.white)
                }
            }
        }
    }

    private var levelsGrid: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("home.levels")).font(.headline)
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

    private var modePicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("home.mode")).font(.headline)
            HStack(spacing: 12) {
                ForEach(GameMode.allCases) { m in
                    Button {
                        Haptics.tap()
                        app.mode = m
                    } label: {
                        Label(m.title, systemImage: m.icon)
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(app.mode == m ? AnyShapeStyle(Theme.brand) : AnyShapeStyle(Theme.card),
                                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(PressableStyle())
                    .foregroundStyle(.white)
                }
            }
        }
    }

    private var startButton: some View {
        VStack(spacing: 6) {
            Button {
                Haptics.heavy()
                playing = true
            } label: {
                Text(L("home.start"))
            }
            .buttonStyle(BigButtonStyle(gradient: Theme.fire))
            .disabled(!canStart)
            .opacity(canStart ? 1 : 0.5)
            if app.players.count < 2 {
                Text(L("players.needTwo")).font(.caption).foregroundStyle(.white.opacity(0.6))
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background(Color.black.opacity(0.35).ignoresSafeArea())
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

    private func makeEngine() -> GameEngine {
        let levels = app.selectedLevels.filter { !isLocked($0) }
        let engine = GameEngine(players: app.players,
                                levels: levels.isEmpty ? [.chill] : levels,
                                mode: app.mode,
                                customCards: store.isPremium ? app.customCards : [])
        let premium = store.isPremium
        let appState = app
        engine.canUse = { level in
            if !level.isPremium || premium { return true }
            return level == .flirty && appState.flirtyFreeLeftToday > 0
        }
        engine.onUse = { level in
            if level == .flirty && !premium { appState.consumeFlirtyFree() }
        }
        return engine
    }
}

struct LevelTile: View {
    let level: Level
    let selected: Bool
    let locked: Bool
    let freeBadge: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(level.emoji).font(.system(size: 34))
                Spacer()
                if locked {
                    Image(systemName: "lock.fill")
                        .foregroundStyle(Theme.gold)
                        .padding(8)
                        .background(.black.opacity(0.35), in: Circle())
                } else if selected {
                    Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(.white)
                }
            }
            Text(level.title).font(.headline.weight(.heavy))
            Text(level.subtitle)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.8))
                .lineLimit(2, reservesSpace: true)
            if let badge = freeBadge {
                Text(badge)
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(.white.opacity(0.25), in: Capsule())
            } else if level.isAdult {
                Text("18+")
                    .font(.caption2.weight(.black))
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(.black.opacity(0.3), in: Capsule())
            }
        }
        .foregroundStyle(.white)
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(level.gradient)
                .opacity(selected || locked ? 1 : 0.35)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(.white.opacity(selected ? 0.9 : 0.1), lineWidth: selected ? 3 : 1)
        )
        .saturation(locked ? 0.55 : 1)
        .scaleEffect(selected ? 1.0 : 0.97)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: selected)
    }
}
