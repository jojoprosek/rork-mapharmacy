import SwiftUI

// Porcelaine, graphite, vert pharmacie ; corail pour la livraison en direct, ambre pour l'ordonnance.
enum Theme {
    static let canvas = Color(red: 0.957, green: 0.957, blue: 0.937)
    static let surface = Color.white
    static let graphite = Color(red: 0.063, green: 0.075, blue: 0.071)
    static let green = Color(red: 0.0, green: 0.722, blue: 0.408)
    static let tint = Color(red: 0.886, green: 0.969, blue: 0.925)
    static let coral = Color(red: 1.0, green: 0.42, blue: 0.239)
    static let amber = Color(red: 0.91, green: 0.631, blue: 0.0)
}

/// Bouton capsule principal : noir graphite ou vert.
struct CapsuleButtonStyle: ButtonStyle {
    var fill = Theme.graphite
    var foreground = Color.white
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(fill, in: Capsule())
            .opacity(isEnabled ? 1 : 0.35)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == CapsuleButtonStyle {
    static var dark: CapsuleButtonStyle { CapsuleButtonStyle() }
    static var green: CapsuleButtonStyle { CapsuleButtonStyle(fill: Theme.green) }
    static var light: CapsuleButtonStyle { CapsuleButtonStyle(fill: Theme.surface, foreground: Theme.graphite) }
    static var soft: CapsuleButtonStyle { CapsuleButtonStyle(fill: Theme.tint, foreground: Theme.graphite) }
}

/// Carte qui s'enfonce légèrement, avec une vibration douce.
struct TileButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(.snappy(duration: 0.25), value: configuration.isPressed)
            .sensoryFeedback(.impact(flexibility: .soft), trigger: configuration.isPressed) { _, pressed in pressed }
    }
}

extension ButtonStyle where Self == TileButtonStyle {
    static var tile: TileButtonStyle { TileButtonStyle() }
}

extension View {
    func card(padding: CGFloat = 16) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    /// Fond porcelaine et marges communes à tous les écrans.
    func screen() -> some View {
        self.foregroundStyle(Theme.graphite)
            .background(Theme.canvas.ignoresSafeArea())
    }
}

extension Int {
    var gnf: String {
        formatted(.number.locale(Locale(identifier: "fr_FR"))) + " GNF"
    }
}

extension Double {
    var distanceText: String {
        if self < 1000 { return "\(Int((self / 10).rounded()) * 10) m" }
        return String(format: "%.1f km", self / 1000).replacingOccurrences(of: ".", with: ",")
    }

    /// Estimation de marche (environ 80 m par minute).
    var walkMinutes: Int { max(1, Int((self / 80).rounded())) }
}

extension Date {
    var relativeFR: String {
        formatted(.relative(presentation: .named).locale(Locale(identifier: "fr_FR")))
    }
}
