import SwiftUI

/// Bottom sheet: fast add (Enter adds and keeps focus), tap a player to edit
/// gender / attraction / avatar, swipe to delete.
struct PlayersSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var gender: Gender = .woman
    @State private var error: String?
    @State private var editing: Player?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Capsule().fill(Neon.border).frame(width: 40, height: 4).frame(maxWidth: .infinity)
                .padding(.top, 10)

            HStack {
                Text(L("players.title")).font(AppFont.display(22)).foregroundStyle(Neon.text)
                Spacer()
                Pill(text: "\(app.players.count)")
            }

            // Quick add row
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    TextField(L("players.namePlaceholder"), text: $name)
                        .font(AppFont.bold(17))
                        .foregroundStyle(Neon.text)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .submitLabel(.next)
                        .focused($focused)
                        .onSubmit(add)
                        .padding(.horizontal, 16)
                        .frame(height: 52)
                        .background(Neon.raised, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    Button(action: add) {
                        Image(systemName: "plus")
                            .font(.system(size: 20, weight: .heavy))
                            .foregroundStyle(Neon.ink)
                            .frame(width: 52, height: 52)
                            .background(Neon.truth, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .neonGlow(Neon.truth, opacity: 0.35)
                    }
                    .buttonStyle(PressableStyle())
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                HStack(spacing: 8) {
                    ForEach(Gender.allCases) { g in
                        Button {
                            Haptics.tap()
                            gender = g
                        } label: {
                            Text("\(g.symbol) \(g.label)")
                                .font(AppFont.bold(14))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .foregroundStyle(gender == g ? Neon.ink : Neon.text)
                                .frame(maxWidth: .infinity, minHeight: 40)
                                .background(gender == g ? Neon.violet : Neon.raised, in: Capsule())
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
                if let error {
                    Text(error).font(AppFont.medium(13)).foregroundStyle(Neon.dare)
                }
            }

            List {
                ForEach(app.players) { p in
                    Button { editing = p } label: { PlayerRow(player: p) }
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                }
                .onDelete { app.players.remove(atOffsets: $0) }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)

            Button(app.players.count < 2 ? L("players.needTwo") : L("players.letsPlay")) { dismiss() }
                .buttonStyle(NeonButtonStyle(kind: .primary(Neon.magenta)))
                .disabled(app.players.count < 2)
                .padding(.bottom, 8)
        }
        .padding(.horizontal, Neon.padding)
        .background(Neon.surface.ignoresSafeArea())
        .presentationDetents([.fraction(0.88)])
        .presentationCornerRadius(28)
        .presentationDragIndicator(.hidden)
        .sheet(item: $editing) { p in PlayerEditor(player: p) }
        .onAppear { if app.players.isEmpty { focused = true } }
    }

    private func add() {
        let trimmed = String(name.trimmingCharacters(in: .whitespaces).prefix(20))
        guard !trimmed.isEmpty else { return }
        if app.players.contains(where: { $0.name.lowercased() == trimmed.lowercased() }) {
            error = L("players.duplicate")
            Haptics.warning()
            return
        }
        guard app.players.count < 20 else { return }
        error = nil
        // Sensible default: into the opposite gender; editable per player.
        let into: Set<Gender> = gender == .man ? [.woman] : gender == .woman ? [.man] : Set(Gender.allCases)
        let used = Set(app.players.map(\.avatar))
        let avatar = Player.avatars.first { !used.contains($0) } ?? Player.avatars.randomElement()!
        withAnimation { app.players.append(Player(name: trimmed, gender: gender, interestedIn: into, avatar: avatar)) }
        name = ""
        focused = true
        Haptics.success()
    }
}

struct PlayerRow: View {
    let player: Player
    var body: some View {
        HStack(spacing: 12) {
            Text(player.avatar)
                .font(.system(size: 26))
                .frame(width: 46, height: 46)
                .background(Neon.raised, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(player.name).font(AppFont.bold(16)).foregroundStyle(Neon.text)
                Text("\(player.gender.symbol) \(player.gender.label) · \(L("players.into")) \(intoText)")
                    .font(AppFont.medium(13))
                    .foregroundStyle(Neon.muted)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Image(systemName: "slider.horizontal.3").foregroundStyle(Neon.muted)
        }
        .padding(10)
        .background(Neon.bg.opacity(0.5), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var intoText: String {
        if player.interestedIn.count == Gender.allCases.count { return L("players.everyone") }
        if player.interestedIn.isEmpty { return L("players.nobody") }
        return Gender.allCases.filter { player.interestedIn.contains($0) }.map(\.pluralLabel).joined(separator: " & ")
    }
}

struct PlayerEditor: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State var player: Player

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Capsule().fill(Neon.border).frame(width: 40, height: 4).frame(maxWidth: .infinity).padding(.top, 10)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 8), spacing: 8) {
                    ForEach(Player.avatars, id: \.self) { a in
                        Text(a)
                            .font(.system(size: 24))
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(player.avatar == a ? Neon.magenta : Neon.raised, in: Circle())
                            .onTapGesture { Haptics.tap(); player.avatar = a }
                    }
                }

                section(L("players.name")) {
                    TextField(L("players.namePlaceholder"), text: $player.name)
                        .font(AppFont.bold(18))
                        .foregroundStyle(Neon.text)
                        .padding(.horizontal, 16)
                        .frame(height: 52)
                        .background(Neon.raised, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                section(L("players.gender")) {
                    HStack(spacing: 8) {
                        ForEach(Gender.allCases) { g in
                            chip("\(g.symbol) \(g.label)", on: player.gender == g, color: Neon.violet) { player.gender = g }
                        }
                    }
                }

                section(L("players.attractedTo")) {
                    HStack(spacing: 8) {
                        ForEach(Gender.allCases) { g in
                            chip(g.pluralLabel, on: player.interestedIn.contains(g), color: Neon.magenta) {
                                if player.interestedIn.contains(g) { player.interestedIn.remove(g) } else { player.interestedIn.insert(g) }
                            }
                        }
                    }
                    Text(L("players.attractedHint")).font(AppFont.medium(13)).foregroundStyle(Neon.muted)
                }

                Button(L("common.save")) { save() }
                    .buttonStyle(NeonButtonStyle(kind: .primary(Neon.truth)))
                    .disabled(player.name.trimmingCharacters(in: .whitespaces).isEmpty)

                Button(role: .destructive) {
                    app.players.removeAll { $0.id == player.id }
                    dismiss()
                } label: {
                    Label(L("players.remove"), systemImage: "trash").font(AppFont.bold(15))
                        .frame(maxWidth: .infinity)
                }
                .foregroundStyle(Neon.dare)
            }
            .padding(.horizontal, Neon.padding)
            .padding(.bottom, 20)
        }
        .background(Neon.surface.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationCornerRadius(28)
    }

    private func save() {
        player.name = String(player.name.trimmingCharacters(in: .whitespaces).prefix(20))
        if let i = app.players.firstIndex(where: { $0.id == player.id }) { app.players[i] = player }
        Haptics.success()
        dismiss()
    }

    @ViewBuilder
    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased()).font(AppFont.bold(11)).kerning(0.66).foregroundStyle(Neon.muted)
            content()
        }
    }

    private func chip(_ title: String, on: Bool, color: Color, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Text(title)
                .font(AppFont.bold(14))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(on ? Neon.ink : Neon.text)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(on ? color : Neon.raised, in: Capsule())
        }
        .buttonStyle(PressableStyle())
    }
}
