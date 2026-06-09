import Combine
import SwiftUI

enum AccentPreset: String, CaseIterable, Identifiable, Codable {
    case orange, blue, pink, green, purple, red, cyan

    var id: String { rawValue }

    var title: String {
        switch self {
        case .orange: "Orange"
        case .blue: "Blå"
        case .pink: "Rosa"
        case .green: "Grön"
        case .purple: "Lila"
        case .red: "Röd"
        case .cyan: "Cyan"
        }
    }

    var color: Color {
        switch self {
        case .orange: .orange
        case .blue: .blue
        case .pink: .pink
        case .green: .green
        case .purple: .purple
        case .red: .red
        case .cyan: .cyan
        }
    }
}

enum CollapsedMusicStyle: String, CaseIterable, Identifiable, Codable {
    case titleOnly
    case titleAndArtist

    var id: String { rawValue }

    var title: String {
        switch self {
        case .titleOnly: "Bara låttitel"
        case .titleAndArtist: "Titel + artist"
        }
    }
}

@MainActor
final class UserPreferences: ObservableObject {
    static let shared = UserPreferences()

    @Published var enabledModes: Set<NotchMode> {
        didSet { persistEnabledModes() }
    }
    @Published var accentPreset: AccentPreset {
        didSet { UserDefaults.standard.set(accentPreset.rawValue, forKey: Keys.accent) }
    }
    @Published var globalHotkeysEnabled: Bool {
        didSet { UserDefaults.standard.set(globalHotkeysEnabled, forKey: Keys.globalHotkeys) }
    }
    @Published var collapsedMusicStyle: CollapsedMusicStyle {
        didSet { UserDefaults.standard.set(collapsedMusicStyle.rawValue, forKey: Keys.collapsedMusic) }
    }
    @Published var checkUpdatesOnLaunch: Bool {
        didSet { UserDefaults.standard.set(checkUpdatesOnLaunch, forKey: Keys.checkUpdates) }
    }
    @Published var useMediaRemoteFallback: Bool {
        didSet { UserDefaults.standard.set(useMediaRemoteFallback, forKey: Keys.mediaRemote) }
    }
    /// Tom = alla kalendrar. Annars bara valda ID:n (iCloud, Google via Kalender.app, m.fl.).
    @Published var selectedCalendarIDs: Set<String> {
        didSet { UserDefaults.standard.set(Array(selectedCalendarIDs), forKey: Keys.selectedCalendars) }
    }
    @Published var selectedFootballCompetitions: Set<String> {
        didSet { UserDefaults.standard.set(Array(selectedFootballCompetitions), forKey: Keys.footballCompetitions) }
    }

    var accentColor: Color { accentPreset.color }

    var enabledModesOrdered: [NotchMode] {
        NotchMode.allCases.filter { enabledModes.contains($0) }
    }

    private enum Keys {
        static let enabledModes = "notchy.enabledModes"
        static let accent = "notchy.accent"
        static let globalHotkeys = "notchy.globalHotkeys"
        static let collapsedMusic = "notchy.collapsedMusic"
        static let checkUpdates = "notchy.checkUpdates"
        static let mediaRemote = "notchy.mediaRemote"
        static let selectedCalendars = "notchy.selectedCalendars"
        static let footballCompetitions = "notchy.football.competitions"
    }

    init() {
        if let stored = UserDefaults.standard.array(forKey: Keys.enabledModes) as? [String] {
            let modes = Set(stored.compactMap(NotchMode.init(rawValue:)))
            enabledModes = modes.isEmpty ? Set(NotchMode.allCases) : modes
        } else {
            enabledModes = Set(NotchMode.allCases)
        }

        if let raw = UserDefaults.standard.string(forKey: Keys.accent),
           let preset = AccentPreset(rawValue: raw) {
            accentPreset = preset
        } else {
            accentPreset = .orange
        }

        globalHotkeysEnabled = UserDefaults.standard.object(forKey: Keys.globalHotkeys) as? Bool ?? true

        if let raw = UserDefaults.standard.string(forKey: Keys.collapsedMusic),
           let style = CollapsedMusicStyle(rawValue: raw) {
            collapsedMusicStyle = style
        } else {
            collapsedMusicStyle = .titleAndArtist
        }

        checkUpdatesOnLaunch = UserDefaults.standard.object(forKey: Keys.checkUpdates) as? Bool ?? true
        useMediaRemoteFallback = UserDefaults.standard.object(forKey: Keys.mediaRemote) as? Bool ?? true

        if let stored = UserDefaults.standard.array(forKey: Keys.selectedCalendars) as? [String] {
            selectedCalendarIDs = Set(stored)
        } else {
            selectedCalendarIDs = []
        }

        if let stored = UserDefaults.standard.array(forKey: Keys.footballCompetitions) as? [String] {
            selectedFootballCompetitions = Set(stored)
        } else {
            selectedFootballCompetitions = Set(["PL", "CL", "EC", "WC", "BL1", "ALLSV"])
        }
    }

    func isFootballCompetitionSelected(_ code: String) -> Bool {
        selectedFootballCompetitions.contains(code)
    }

    func setFootballCompetitionSelected(_ selected: Bool, code: String) {
        var codes = selectedFootballCompetitions
        if selected {
            codes.insert(code)
        } else if codes.count > 1 {
            codes.remove(code)
        }
        selectedFootballCompetitions = codes
    }

    func isCalendarSelected(_ id: String, allIDs: Set<String>) -> Bool {
        selectedCalendarIDs.isEmpty || selectedCalendarIDs.contains(id)
    }

    func setCalendarSelected(_ selected: Bool, id: String, allIDs: Set<String>) {
        var ids = selectedCalendarIDs
        if ids.isEmpty, !selected {
            ids = allIDs
            ids.remove(id)
        } else if selected {
            ids.insert(id)
            if ids == allIDs { ids = [] }
        } else {
            ids.remove(id)
        }
        selectedCalendarIDs = ids
    }

    func isEnabled(_ mode: NotchMode) -> Bool {
        enabledModes.contains(mode)
    }

    func setEnabled(_ enabled: Bool, for mode: NotchMode) {
        var modes = enabledModes
        if enabled {
            modes.insert(mode)
        } else {
            modes.remove(mode)
            if modes.isEmpty {
                modes.insert(.music)
            }
        }
        enabledModes = modes
    }

    private func persistEnabledModes() {
        UserDefaults.standard.set(enabledModes.map(\.rawValue), forKey: Keys.enabledModes)
    }
}
