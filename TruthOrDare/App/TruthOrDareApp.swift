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
                .tint(Color(hex: 0xFF3CAC))
        }
    }
}

struct RootView: View {
    @Environment(AppState.self) private var app
    @Environment(Store.self) private var store

    var body: some View {
        @Bindable var app = app
        ZStack {
            Theme.background.ignoresSafeArea()
            if app.hasOnboarded {
                HomeView()
                    .transition(.opacity)
            } else {
                OnboardingView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.4), value: app.hasOnboarded)
        .fullScreenCover(item: $app.paywallSource) { source in
            PaywallView(source: source)
        }
        .task {
            Notifier.scheduleSpicyTeaser(isPremium: store.isPremium)
            if await Notifier.isAuthorized() { Notifier.scheduleWeekly() }
        }
    }
}
