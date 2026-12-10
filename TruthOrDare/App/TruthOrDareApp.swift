import SwiftUI

@main
struct TruthOrDareApp: App {
    @State private var app = AppState()
    @State private var store = Store()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .environment(store)
                .preferredColorScheme(.dark)
                .tint(Neon.magenta)
        }
    }
}

struct RootView: View {
    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store

    var body: some View {
        @Bindable var app = app
        Group {
            if app.hasOnboarded {
                HomeView().transition(.opacity)
            } else {
                OnboardingView().transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: app.hasOnboarded)
        .fullScreenCover(item: $app.paywallSource) { source in
            PaywallView(source: source)
        }
        .task {
            if app.hasOnboarded && !app.notificationsAsked {
                app.notificationsAsked = true
                _ = await Notifier.requestPermission()
            }
            if await Notifier.isAuthorized() {
                Notifier.scheduleSpicyTeaser(isPremium: store.isPremium)
                Notifier.scheduleWeekly()
            }
        }
    }
}
