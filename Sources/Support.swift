import SwiftUI

/// Sprache umschalten: tr("Deutsch", "English"). Die Sprache steht in den Einstellungen.
func tr(_ de: String, _ en: String) -> String {
    UserDefaults.standard.string(forKey: "language") == "en" ? en : de
}

func tempString(_ c: Double?, f: Bool) -> String {
    guard let c else { return "–" }
    return f ? String(format: "%.0f °F", c * 9 / 5 + 32) : String(format: "%.0f °C", c)
}

/// Ruhiger Hintergrund mit leichtem blauen Schimmer oben.
struct AppBackground: View {
    var body: some View {
        ZStack {
            Color(.systemBackground)
            RadialGradient(colors: [Color.blue.opacity(0.28), .clear],
                           center: UnitPoint(x: 0.5, y: 0.1),
                           startRadius: 0, endRadius: 460)
        }
        .ignoresSafeArea()
    }
}

extension View {
    /// Milchglas-Karte (Material + feiner Rand + weicher Schatten).
    func glassCard(corner: CGFloat = 18) -> some View {
        self
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: corner, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous)
                .stroke(Color.white.opacity(0.14), lineWidth: 1))
            .shadow(color: .black.opacity(0.25), radius: 10, y: 5)
    }
}
