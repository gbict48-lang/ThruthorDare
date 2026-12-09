import SwiftUI

/// List of players with add / edit / delete. Used in onboarding and as a sheet.
struct PlayersEditorList: View {
    @Environment(AppState.self) private var app
    var compact = false
    @State private var editing: Player?
    @State private var addingNew = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L("players.title"))
                .font(.system(size: compact ? 30 : 26, weight: .black, design: .rounded))
                .padding(.horizontal, 24)
            Text(L("players.subtitle"))
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.7))
                .padding(.horizontal, 24)

            ScrollView {
                VStack(spacing: 10) {
                    ForEach(app.players) { player in
                        Button { editing = player } label: { PlayerRow(player: player) }
                            .buttonStyle(PressableStyle())
                    }
                    Button {
                        Haptics.tap()
                        addingNew = true
                    } label: {
                        Label(L("players.add"), systemImage: "plus.circle.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(16)
                            .glass()
                    }
                    .buttonStyle(PressableStyle())
                }
                .padding(.horizontal, 24)
            }
        }
        .sheet(item: $editing) { player in
            PlayerEditor(player: player, isNew: false)
        }
        .sheet(isPresented: $addingNew) {
            PlayerEditor(player: Player(name: "", gender: .woman, interestedIn: [.man],
                                        avatar: Player.avatars.randomElement() ?? "😈"),
                         isNew: true)
        }
    }
}

struct PlayerRow: View {
    let player: Player
    var body: some View {
        HStack(spacing: 14) {
            Text(player.avatar)
                .font(.system(size: 30))
                .frame(width: 50, height: 50)
                .background(Circle().fill(Theme.brand).opacity(0.5))
            VStack(alignment: .leading, spacing: 3) {
                Text(player.name).font(.headline)
                Text("\(player.gender.symbol) \(player.gender.label) · \(L("players.into")) \(intoText)")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.65))
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(.white.opacity(0.4))
        }
        .padding(12)
        .glass()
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
    let isNew: Bool
    @FocusState private var nameFocused: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    // Avatar picker
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(Player.avatars, id: \.self) { a in
                                Text(a)
                                    .font(.system(size: 30))
                                    .frame(width: 54, height: 54)
                                    .background(player.avatar == a ? AnyShapeStyle(Theme.brand) : AnyShapeStyle(Theme.card), in: Circle())
                                    .onTapGesture { Haptics.tap(); player.avatar = a }
                            }
                        }
                    }

                    section(L("players.name")) {
                        TextField(L("players.namePlaceholder"), text: $player.name)
                            .font(.title3.weight(.semibold))
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                            .focused($nameFocused)
                            .padding(14)
                            .glass(radius: 14)
                    }

                    section(L("players.gender")) {
                        HStack(spacing: 10) {
                            ForEach(Gender.allCases) { g in
                                chip("\(g.symbol) \(g.label)", selected: player.gender == g) {
                                    player.gender = g
                                }
                            }
                        }
                    }

                    section(L("players.attractedTo")) {
                        HStack(spacing: 10) {
                            ForEach(Gender.allCases) { g in
                                chip(g.pluralLabel, selected: player.interestedIn.contains(g)) {
                                    if player.interestedIn.contains(g) { player.interestedIn.remove(g) }
                                    else { player.interestedIn.insert(g) }
                                }
                            }
                        }
                        Text(L("players.attractedHint"))
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.6))
                    }

                    if !isNew {
                        Button(role: .destructive) {
                            app.players.removeAll { $0.id == player.id }
                            dismiss()
                        } label: {
                            Label(L("players.remove"), systemImage: "trash")
                                .frame(maxWidth: .infinity)
                        }
                        .padding(.top, 8)
                    }
                }
                .padding(24)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(isNew ? L("players.new") : player.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L("common.cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("common.save")) { save() }
                        .fontWeight(.bold)
                        .disabled(player.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear { if isNew { nameFocused = true } }
        }
        .presentationDetents([.large])
    }

    private func save() {
        player.name = player.name.trimmingCharacters(in: .whitespaces)
        if let i = app.players.firstIndex(where: { $0.id == player.id }) {
            app.players[i] = player
        } else {
            app.players.append(player)
        }
        Haptics.success()
        dismiss()
    }

    @ViewBuilder
    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.caption.weight(.bold))
                .foregroundStyle(.white.opacity(0.6))
            content()
        }
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(selected ? AnyShapeStyle(Theme.brand) : AnyShapeStyle(Theme.card),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.stroke))
        }
        .buttonStyle(PressableStyle())
    }
}
