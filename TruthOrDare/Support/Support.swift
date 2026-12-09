import SwiftUI
import UIKit

/// Localized string lookup. Language follows the device (via *.lproj).
func L(_ key: String) -> String {
    NSLocalizedString(key, comment: "")
}

/// Localized format string, e.g. LF("game.turn", name).
func LF(_ key: String, _ args: CVarArg...) -> String {
    String(format: NSLocalizedString(key, comment: ""), locale: Locale.current, arguments: args)
}

enum AppConfig {
    static let appName = "Truth or Dare??"

    // StoreKit product identifiers: create these EXACT ids in App Store Connect.
    static let weeklyID = "tod.premium.weekly"
    static let yearlyID = "tod.premium.yearly"
    static let lifetimeID = "tod.premium.lifetime"
    static let allProductIDs = [weeklyID, yearlyID, lifetimeID]

    /// Free taste of the Flirty level per day.
    static let freeFlirtyCardsPerDay = 3
    /// After this many free cards in one game, the "heating up" paywall appears once.
    static let softPaywallAfterCards = 12

    // Required for subscriptions (App Review 3.1.2). Replace privacy URL with your own page.
    static let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let privacyURL = URL(string: "https://github.com/gbict48-lang/ThruthorDare/blob/main/PRIVACY.md")!
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

enum Theme {
    static let background = LinearGradient(
        colors: [Color(hex: 0x12051F), Color(hex: 0x1E0B36), Color(hex: 0x2A0A2E)],
        startPoint: .top, endPoint: .bottom)
    static let brand = LinearGradient(
        colors: [Color(hex: 0xFF3CAC), Color(hex: 0x784BA0), Color(hex: 0x2B86C5)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let fire = LinearGradient(
        colors: [Color(hex: 0xFF512F), Color(hex: 0xDD2476)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let gold = LinearGradient(
        colors: [Color(hex: 0xFDE68A), Color(hex: 0xF59E0B)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let truth = LinearGradient(
        colors: [Color(hex: 0x22D3EE), Color(hex: 0x6366F1)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let dare = LinearGradient(
        colors: [Color(hex: 0xFB7185), Color(hex: 0xE11D48)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let card = Color.white.opacity(0.08)
    static let stroke = Color.white.opacity(0.14)
}

enum Haptics {
    static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func heavy() { UIImpactFeedbackGenerator(style: .heavy).impactOccurred() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func warning() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
}

/// Simple Codable persistence in UserDefaults.
enum Persist {
    static func save<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    static func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}

// MARK: - Reusable view styles

struct GlassBackground: ViewModifier {
    var radius: CGFloat = 22
    func body(content: Content) -> some View {
        content
            .background(Theme.card, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Theme.stroke, lineWidth: 1))
    }
}

extension View {
    func glass(radius: CGFloat = 22) -> some View { modifier(GlassBackground(radius: radius)) }
}

struct BigButtonStyle: ButtonStyle {
    var gradient: LinearGradient = Theme.brand
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 19, weight: .heavy, design: .rounded))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(gradient, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: .black.opacity(0.35), radius: 12, y: 6)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}
