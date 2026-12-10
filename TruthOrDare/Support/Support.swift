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

    // Required for subscriptions (App Review 3.1.2).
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

// MARK: - "Neon Night" design tokens

enum Neon {
    static let bg = Color(hex: 0x130A2E)
    static let surface = Color(hex: 0x1E1245)
    static let raised = Color(hex: 0x2A1B5E)
    static let border = Color(hex: 0x3B2A7A)
    static let text = Color.white
    static let muted = Color(hex: 0xB9AEE0)
    /// Text on any accent color is always dark ink.
    static let ink = Color(hex: 0x130A2E)

    static let truth = Color(hex: 0x2DE2C6)
    static let dare = Color(hex: 0xFF4D5E)
    static let magenta = Color(hex: 0xFF2E88)
    static let violet = Color(hex: 0xA78BFA)
    static let yellow = Color(hex: 0xFFC83D)
    static let green = Color(hex: 0x3DDC84)

    static let veil = Color(hex: 0x130A2E, alpha: 0.62)

    static let padding: CGFloat = 20
    static let cardRadius: CGFloat = 28
    static let buttonRadius: CGFloat = 20
}

enum AppFont {
    /// Unbounded Bold — headings, buttons, card tags.
    static func display(_ size: CGFloat) -> Font { .custom("Unbounded-Bold", fixedSize: size) }
    /// Unbounded Black — hero numbers and names.
    static func black(_ size: CGFloat) -> Font { .custom("Unbounded-Black", fixedSize: size) }
    static func body(_ size: CGFloat) -> Font { .custom("DMSans-14pt", fixedSize: size) }
    static func medium(_ size: CGFloat) -> Font { .custom("DMSans-14ptMedium", fixedSize: size) }
    static func bold(_ size: CGFloat) -> Font { .custom("DMSans-14ptBold", fixedSize: size) }
}

extension View {
    /// Neon glow in the element's own color (used instead of drop shadows).
    func neonGlow(_ color: Color, opacity: Double = 0.45, radius: CGFloat = 14) -> some View {
        shadow(color: color.opacity(opacity), radius: radius)
    }

    /// Full-screen night background with two blurred accent glows.
    /// Lives in .background so it can never widen the layout.
    func neonBackground(_ a: Color = Neon.magenta, _ b: Color = Neon.violet) -> some View {
        background(NeonBackdrop(a: a, b: b).ignoresSafeArea())
    }
}

struct NeonBackdrop: View {
    var a: Color
    var b: Color
    var body: some View {
        ZStack {
            Neon.bg
            GeometryReader { geo in
                Circle()
                    .fill(RadialGradient(colors: [a.opacity(0.45), a.opacity(0)], center: .center, startRadius: 0, endRadius: 210))
                    .frame(width: 420, height: 420)
                    .position(x: 40, y: 30)
                Circle()
                    .fill(RadialGradient(colors: [b.opacity(0.38), b.opacity(0)], center: .center, startRadius: 0, endRadius: 220))
                    .frame(width: 440, height: 440)
                    .position(x: geo.size.width - 40, y: geo.size.height - 120)
            }
            .blur(radius: 30)
            .animation(.easeInOut(duration: 0.6), value: a.description)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Buttons

enum NeonButtonKind { case primary(Color), secondary, ghost }

struct NeonButtonStyle: ButtonStyle {
    var kind: NeonButtonKind = .primary(Neon.magenta)
    var height: CGFloat = 56
    var fontSize: CGFloat = 18
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let label = configuration.label
            .font(AppFont.display(fontSize))
            .lineLimit(2)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: height)

        return Group {
            switch kind {
            case .primary(let color):
                label
                    .foregroundStyle(Neon.ink)
                    .background(color, in: RoundedRectangle(cornerRadius: Neon.buttonRadius, style: .continuous))
                    .neonGlow(color, opacity: isEnabled ? 0.45 : 0)
            case .secondary:
                label
                    .foregroundStyle(Neon.text)
                    .background(Neon.raised, in: RoundedRectangle(cornerRadius: Neon.buttonRadius, style: .continuous))
            case .ghost:
                label
                    .foregroundStyle(Neon.text)
                    .overlay(RoundedRectangle(cornerRadius: Neon.buttonRadius, style: .continuous).stroke(Neon.border, lineWidth: 2))
            }
        }
        .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.4)
        .scaleEffect(configuration.isPressed ? 0.97 : 1)
        .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// 48pt round icon button on a raised fill.
struct IconCircle: View {
    let systemName: String
    var tint: Color = Neon.text
    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 18, weight: .bold))
            .foregroundStyle(tint)
            .frame(width: 44, height: 44)
            .background(Neon.raised, in: Circle())
    }
}

struct Pill: View {
    let text: String
    var color: Color = Neon.raised
    var textColor: Color = Neon.text
    var body: some View {
        Text(text)
            .font(AppFont.bold(13))
            .foregroundStyle(textColor)
            .lineLimit(1)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(color, in: Capsule())
    }
}

struct Badge: View {
    let text: String
    var color: Color = Neon.yellow
    var textColor: Color = Neon.ink
    var body: some View {
        Text(text.uppercased())
            .font(AppFont.bold(11))
            .kerning(0.66)
            .foregroundStyle(textColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(color, in: Capsule())
    }
}

/// 1–5 flame intensity markers.
struct Flames: View {
    let count: Int
    var max: Int = 5
    var lit: Color = .white
    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<max, id: \.self) { i in
                Image(systemName: "flame.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(i < count ? lit : Neon.ink.opacity(0.3))
            }
        }
    }
}

/// Simple emoji confetti burst.
struct ConfettiView: View {
    @State private var animate = false
    private let pieces: [(String, CGFloat, CGFloat, Double)] = (0..<28).map { _ in
        (["🎉", "✨", "🔥", "💜", "⭐️", "🍾"].randomElement()!,
         CGFloat.random(in: -180...180),
         CGFloat.random(in: 320...720),
         Double.random(in: 0...0.5))
    }

    var body: some View {
        ZStack {
            ForEach(pieces.indices, id: \.self) { i in
                Text(pieces[i].0)
                    .font(.system(size: 26))
                    .offset(x: animate ? pieces[i].1 : 0, y: animate ? pieces[i].2 : -40)
                    .rotationEffect(.degrees(animate ? Double(pieces[i].1) : 0))
                    .opacity(animate ? 0 : 1)
                    .animation(.easeOut(duration: 2.4).delay(pieces[i].3), value: animate)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .allowsHitTesting(false)
        .onAppear { animate = true }
    }
}

@MainActor enum Haptics {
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

/// Remembers which cards were already seen, across app launches,
/// so the same card doesn't come back until the deck is exhausted.
enum SeenCards {
    private static let key = "seenCards"
    private static var cache: Set<String> = Set(UserDefaults.standard.stringArray(forKey: key) ?? [])

    static func contains(_ id: String) -> Bool { cache.contains(id) }
    static func insert(_ id: String) {
        cache.insert(id)
        UserDefaults.standard.set(Array(cache), forKey: key)
    }
    static func reset(_ ids: [String]) {
        cache.subtract(ids)
        UserDefaults.standard.set(Array(cache), forKey: key)
    }
}

// MARK: - Looping decorations
// phaseAnimator keeps the loop inside the view's own render effects, so it never
// drags the layout along (a repeatForever on a value can animate the view's
// position from its pre-layout spot, which left emojis floating over text).
extension View {
    /// Gentle rock + float, for decorative emojis.
    func bobbing(from a: Double, to b: Double, lift: CGFloat, duration: Double = 2) -> some View {
        phaseAnimator([false, true]) { content, up in
            content.rotationEffect(.degrees(up ? b : a)).offset(y: up ? -lift : 0)
        } animation: { _ in .easeInOut(duration: duration) }
    }

    /// Breathing scale.
    func pulsing(from a: CGFloat, to b: CGFloat, duration: Double) -> some View {
        phaseAnimator([false, true]) { content, up in
            content.scaleEffect(up ? b : a)
        } animation: { _ in .easeInOut(duration: duration) }
    }
}
