import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        TabView {
            ModesSettingsView()
                .tabItem { Label("Lägen", systemImage: "square.grid.2x2") }

            AppearanceSettingsView()
                .tabItem { Label("Utseende", systemImage: "paintpalette") }

            ShortcutsSettingsView()
                .tabItem { Label("Kortkommandon", systemImage: "command") }

            GeneralSettingsView()
                .tabItem { Label("Allmänt", systemImage: "gearshape") }

            AboutView()
                .tabItem { Label("Om", systemImage: "info.circle") }
        }
        .frame(width: 540, height: 460)
    }
}

struct ModesSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @ObservedObject private var preferences = UserPreferences.shared

    var body: some View {
        Form {
            Section {
                Text("Slå av lägen du inte använder — de hämtar då inte data i bakgrunden förrän du byter till dem.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Section("Visning") {
                Picker("Var ska Notchy visas?", selection: Binding(
                    get: { appState.presentationMode },
                    set: { appState.selectPresentation($0) }
                )) {
                    ForEach(PresentationMode.allCases) { mode in
                        Label(mode.title, systemImage: mode.icon).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section("Aktiva lägen") {
                ForEach(NotchMode.allCases) { mode in
                    Toggle(isOn: Binding(
                        get: { preferences.isEnabled(mode) },
                        set: { preferences.setEnabled($0, for: mode) }
                    )) {
                        HStack(spacing: 10) {
                            Image(systemName: mode.icon)
                                .foregroundStyle(mode.accentColor)
                                .frame(width: 18)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(mode.title)
                                Text(modeDescription(mode))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            Section("Ihopfällt musikläge") {
                Picker("Visa i notchen", selection: $preferences.collapsedMusicStyle) {
                    ForEach(CollapsedMusicStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
            }

            if preferences.isEnabled(.calendar) {
                CalendarSourceSettingsView()
            }

            if preferences.isEnabled(.football) {
                FootballSettingsView()
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    private func modeDescription(_ mode: NotchMode) -> String {
        switch mode {
        case .music: "Apple Music, Spotify + andra via MediaRemote"
        case .notes: "Snabbanteckning med diktering via Apples taligenkänning"
        case .timer: "Nedräkning med förval"
        case .clipboard: "Filhylla med drag-och-släpp samt senaste kopierade text"
        case .calendar: "Kommande händelser från Kalender"
        case .system: "Batteri och minnesanvändning"
        case .weather: "Väder baserat på din plats"
        case .notifications: "Notiser från Notification Center"
        case .football: "Live, tabell och hela säsongen"
        }
    }
}

struct FootballSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @ObservedObject private var preferences = UserPreferences.shared

    var body: some View {
        Section {
            Text("Välj ligor. Matcher hämtas gratis via openfootball (GitHub). Live, tabell och laginfo använder football-data (10 anrop/min). Süper Lig och Allsvenskan kan även använda api-football.com.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(FootballCompetition.catalog.grouped(by: \.category), id: \.key) { category, items in
                DisclosureGroup(category) {
                    ForEach(items) { competition in
                        Toggle(isOn: Binding(
                            get: { preferences.isFootballCompetitionSelected(competition.code) },
                            set: { preferences.setFootballCompetitionSelected($0, code: competition.code) }
                        )) {
                            Text(competition.name)
                        }
                    }
                }
            }
        } header: {
            Text("Fotboll")
        }
        .onChange(of: preferences.selectedFootballCompetitions) { _, _ in
            Task { await appState.footballStore.refresh() }
        }
    }
}

private extension Array {
    func grouped<Key: Hashable>(by key: (Element) -> Key) -> [(key: Key, value: [Element])] {
        let dict = Dictionary(grouping: self, by: key)
        return dict.keys.sorted { "\($0)" < "\($1)" }.map { ($0, dict[$0] ?? []) }
    }
}

struct CalendarSourceSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @ObservedObject private var preferences = UserPreferences.shared

    private var allCalendarIDs: Set<String> {
        Set(appState.calendarStore.availableSources.flatMap(\.calendars).map(\.id))
    }

    var body: some View {
        Section {
            Text("Notchy läser kalendrar via Apple Kalender. Lägg till Google under Systeminställningar → Internetkonton så dyker de upp här.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if !appState.calendarStore.accessGranted {
                Button("Tillåt kalenderåtkomst") {
                    Task { await appState.calendarStore.requestAccessIfNeeded() }
                }
            } else if appState.calendarStore.availableSources.isEmpty {
                Text("Inga kalendrar hittades")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(appState.calendarStore.availableSources) { source in
                    DisclosureGroup(source.title) {
                        ForEach(source.calendars) { calendar in
                            Toggle(isOn: Binding(
                                get: { preferences.isCalendarSelected(calendar.id, allIDs: allCalendarIDs) },
                                set: { preferences.setCalendarSelected($0, id: calendar.id, allIDs: allCalendarIDs) }
                            )) {
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(Color(hex: calendar.colorHex))
                                        .frame(width: 8, height: 8)
                                    Text(calendar.title)
                                }
                            }
                        }
                    }
                }
            }
        } header: {
            Text("Kalendrar")
        }
        .onAppear {
            Task { await appState.calendarStore.requestAccessIfNeeded() }
        }
        .onChange(of: preferences.selectedCalendarIDs) { _, _ in
            appState.calendarStore.refreshEvents()
        }
    }
}

private extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255
        let g = Double((int >> 8) & 0xFF) / 255
        let b = Double(int & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}

struct AppearanceSettingsView: View {
    @ObservedObject private var preferences = UserPreferences.shared

    var body: some View {
        Form {
            Section("Accentfärg") {
                Picker("Färg", selection: $preferences.accentPreset) {
                    ForEach(AccentPreset.allCases) { preset in
                        HStack {
                            Circle().fill(preset.color).frame(width: 12, height: 12)
                            Text(preset.title)
                        }
                        .tag(preset)
                    }
                }
            }

            Section {
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(NotchyTheme.background)
                        .frame(height: 44)
                        .overlay {
                            HStack {
                                Circle().fill(preferences.accentColor).frame(width: 8, height: 8)
                                Text("Förhandsvisning")
                                    .font(.caption)
                                    .foregroundStyle(NotchyTheme.primary)
                            }
                        }
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

struct GeneralSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @ObservedObject private var preferences = UserPreferences.shared
    @State private var launchAtLogin = LaunchAtLogin.isEnabled
    @State private var launchError: String?

    var body: some View {
        Form {
            Section("Allmänt") {
                Toggle("Starta vid inloggning", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in
                        do {
                            try LaunchAtLogin.setEnabled(enabled)
                            launchError = nil
                        } catch {
                            launchAtLogin = LaunchAtLogin.isEnabled
                            launchError = error.localizedDescription
                        }
                    }

                if let launchError {
                    Text(launchError).font(.caption).foregroundStyle(.orange)
                }

                Toggle("Sök uppdateringar vid start", isOn: $preferences.checkUpdatesOnLaunch)
                Toggle("MediaRemote-reserv", isOn: $preferences.useMediaRemoteFallback)

                Button("Sök uppdatering nu") {
                    Task { await appState.updateChecker.check() }
                }

                if !appState.updateChecker.lastCheckMessage.isEmpty {
                    Text(appState.updateChecker.lastCheckMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Musik") {
                LabeledContent("Apple Music") { Text("Stöds").foregroundStyle(.green) }
                LabeledContent("Spotify") { Text("Stöds").foregroundStyle(.green) }
                LabeledContent("Övriga appar") { Text("Via MediaRemote").foregroundStyle(.secondary) }
            }

            Section("Behörigheter") {
                Button("Visa onboarding igen") {
                    NotificationCenter.default.post(name: AppSettings.showOnboardingNotification, object: nil)
                }
                Text("Globala kortkommandon kräver Tillgänglighet under Integritet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
        .onAppear { launchAtLogin = LaunchAtLogin.isEnabled }
    }
}

struct AboutView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(spacing: 16) {
            Image("MenuBarIcon")
                .resizable()
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            Text("Notchy")
                .font(.title.bold())

            Text("Version \(AppSettings.appVersion)")
                .foregroundStyle(.secondary)

            if let update = appState.updateChecker.availableUpdate {
                Text("Ny version: \(update.manifest.version)")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            Text("En komplett Dynamic Island för Mac — musik, anteckningar, väder, notiser, widget och anpassningsbara kortkommandon.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
