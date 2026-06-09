import SwiftUI

/// Var innehållet visas — notch (mockup) eller flytande panel (samma design).
enum PresentationMode: String, CaseIterable, Identifiable, Codable {
    case notch
    case floating

    var id: String { rawValue }

    var title: String {
        switch self {
        case .notch: "Notch"
        case .floating: "Flytande"
        }
    }

    var icon: String {
        switch self {
        case .notch: "rectangle.topthird.inset.filled"
        case .floating: "rectangle.inset.filled"
        }
    }
}

enum NotchyTheme {
    static let background = Color.black
    static let primary = Color.white
    static let secondary = Color.white.opacity(0.55)
    static let tertiary = Color.white.opacity(0.35)
    static let track = Color.white.opacity(0.18)
    static var accent: Color {
        let raw = UserDefaults.standard.string(forKey: "notchy.accent") ?? AccentPreset.orange.rawValue
        return AccentPreset(rawValue: raw)?.color ?? .orange
    }
    static let switcherBg = Color.white.opacity(0.08)
}
