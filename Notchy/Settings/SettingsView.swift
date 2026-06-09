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
        }
        .formStyle(.grouped)
        .padding()
    }

    private func modeDescription(_ mode: NotchMode) -> String {
        switch mode {
        case .music: "Apple Music, Spotify + andra via MediaRemote"
        case .notes: "Snabbanteckning som sparas automatiskt"
        case .timer: "Nedräkning med förval"
        case .clipboard: "Historik över senaste kopierade text"
        case .calendar: "Kommande händelser från Kalender"
        case .system: "Batteri och minnesanvändning"
        case .weather: "Väder baserat på din plats"
        case .notifications: "Notiser från Notification Center"
        }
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
