import SwiftUI
import StoreKit
import UIKit

struct SettingsView: View {
    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var notificationsOn = false
    @State private var showManage = false
    @State private var showCustom = false

    var body: some View {
        @Bindable var app = app
        NavigationStack {
            List {
                Section {
                    if store.isPremium {
                        Label(L("settings.premiumActive"), systemImage: "crown.fill")
                            .foregroundStyle(Theme.gold)
                        if let end = store.trialEndDate {
                            Text(LF("settings.trialEnds", end.formatted(date: .abbreviated, time: .omitted)))
                                .font(.footnote)
                        }
                        Button(L("settings.manage")) { showManage = true }
                    } else {
                        Button {
                            dismiss()
                            let appState = app
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { appState.showPaywall(.settings) }
                        } label: {
                            Label(store.isEligibleForTrial ? L("home.banner.trial") : L("home.banner.unlock"),
                                  systemImage: "crown.fill")
                                .foregroundStyle(Theme.gold)
                        }
                    }
                    Button(L("paywall.restore")) { Task { await store.restore() } }
                }

                Section(L("settings.game")) {
                    Toggle(L("settings.dareTimer"), isOn: $app.dareTimerEnabled)
                    Button {
                        if store.isPremium {
                            showCustom = true
                        } else {
                            dismiss()
                            let appState = app
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { appState.showPaywall(.customCards) }
                        }
                    } label: {
                        HStack {
                            Label(L("settings.customCards"), systemImage: "square.and.pencil")
                            Spacer()
                            if !store.isPremium { Image(systemName: "lock.fill").foregroundStyle(Theme.gold) }
                        }
                    }
                }

                Section(L("settings.notifications")) {
                    Toggle(L("settings.notificationsToggle"), isOn: $notificationsOn)
                        .onChange(of: notificationsOn) { _, on in
                            Task {
                                if on {
                                    let granted = await Notifier.requestPermission()
                                    if !granted {
                                        notificationsOn = false
                                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                                    }
                                } else {
                                    Notifier.cancelAll()
                                }
                            }
                        }
                }

                Section(L("settings.language")) {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L("settings.languageInfo"))
                            Text(Locale.current.localizedString(forIdentifier: Bundle.main.preferredLocalizations.first ?? "en") ?? "")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }

                Section {
                    Button(L("paywall.terms.link")) { openURL(AppConfig.termsURL) }
                    Button(L("paywall.privacy")) { openURL(AppConfig.privacyURL) }
                    if app.isAdultConfirmed {
                        Button(L("settings.resetAge")) { app.isAdultConfirmed = false; app.selectedLevels.subtract([.spicy, .extreme]); if app.selectedLevels.isEmpty { app.selectedLevels = [.chill] } }
                    }
                } footer: {
                    Text("\(AppConfig.appName) v\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(L("settings.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("common.done")) { dismiss() }.fontWeight(.bold)
                }
            }
            .manageSubscriptionsSheet(isPresented: $showManage)
            .navigationDestination(isPresented: $showCustom) { CustomCardsView() }
            .task { notificationsOn = await Notifier.isAuthorized() }
        }
    }
}

struct CustomCardsView: View {
    @Environment(AppState.self) private var app
    @State private var text = ""
    @State private var kind: CardKind = .dare
    @State private var level: Level = .party

    var body: some View {
        List {
            Section {
                Picker(L("custom.type"), selection: $kind) {
                    Text(L("game.truth")).tag(CardKind.truth)
                    Text(L("game.dare")).tag(CardKind.dare)
                }
                .pickerStyle(.segmented)
                Picker(L("custom.level"), selection: $level) {
                    ForEach(Level.allCases) { Text("\($0.emoji) \($0.title)").tag($0) }
                }
                TextField(L("custom.placeholder"), text: $text, axis: .vertical)
                    .lineLimit(2...5)
                Button(L("custom.add")) {
                    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    app.customCards.append(Card(id: "custom-\(UUID().uuidString)", level: level, kind: kind, text: trimmed, isCustom: true))
                    text = ""
                    Haptics.success()
                }
                .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
            } footer: {
                Text(L("custom.hint"))
            }

            Section(LF("custom.yours", app.customCards.count)) {
                ForEach(app.customCards) { card in
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(card.level.emoji) \(card.kind.title)").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                        Text(card.text)
                    }
                }
                .onDelete { app.customCards.remove(atOffsets: $0) }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(L("settings.customCards"))
    }
}
