import SwiftUI

enum NotchMode: String, CaseIterable, Identifiable, Codable {
    case music
    case notes
    case timer
    case clipboard
    case calendar
    case system
    case weather
    case notifications
    case football

    var id: String { rawValue }

    var title: String {
        switch self {
        case .music: "Musik"
        case .notes: "Anteckningar"
        case .timer: "Timer"
        case .clipboard: "Urklipp & filer"
        case .calendar: "Kalender"
        case .system: "System"
        case .weather: "Väder"
        case .notifications: "Notiser"
        case .football: "Fotboll"
        }
    }

    var icon: String {
        switch self {
        case .music: "music.note"
        case .notes: "note.text"
        case .timer: "timer"
        case .clipboard: "doc.on.clipboard"
        case .calendar: "calendar"
        case .system: "gauge.with.dots.needle.67percent"
        case .weather: "cloud.sun.fill"
        case .notifications: "bell.fill"
        case .football: "soccerball"
        }
    }

    var accentColor: Color {
        switch self {
        case .music: .orange
        case .notes: .yellow
        case .timer: .cyan
        case .clipboard: .purple
        case .calendar: .pink
        case .system: .green
        case .weather: .blue
        case .notifications: .indigo
        case .football: .mint
        }
    }

    /// Innehållshöjd (exkl. fysisk notch + lägesrad).
    var contentHeight: CGFloat {
        switch self {
        case .music: 118
        case .notes: 140
        case .timer: 100
        case .clipboard: 168
        case .calendar: 100
        case .system: 72
        case .weather: 64
        case .notifications: 100
        case .football: 168
        }
    }

    /// Höjd när fotbollsläge visar match- eller lagdetalj.
    static let footballDetailHeight: CGFloat = 228
    /// Höjd när VM-tabellen visar gruppväljare (Grupp A–L).
    static let footballGroupedStandingsHeight: CGFloat = 210

    var expandedSize: CGSize {
        CGSize(width: contentWidth, height: contentHeight)
    }

    private var contentWidth: CGFloat {
        switch self {
        case .music, .notes, .calendar: 420
        case .timer, .weather: 360
        case .clipboard, .notifications, .football: 400
        case .system: 340
        }
    }

    static let notchSwitcherHeight: CGFloat = 36
    static let notchTopInset: CGFloat = 38

    func expandedSize(for presentation: PresentationMode) -> CGSize {
        switch presentation {
        case .notch:
            return CGSize(
                width: contentWidth,
                height: Self.notchTopInset + contentHeight + Self.notchSwitcherHeight + 16
            )
        case .floating:
            return CGSize(width: contentWidth, height: contentHeight + 44)
        }
    }
}
