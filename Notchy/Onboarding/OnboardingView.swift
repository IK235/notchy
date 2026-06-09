import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject private var appState: AppState
    var onComplete: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Image("MenuBarIcon")
                .resizable()
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            Text("Välkommen till Notchy")
                .font(.title2.bold())

            Text("Din Dynamic Island för Mac. Hovra över notchen för att expandera och byt läge med ikonerna längst ner.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 10) {
                onboardingRow(
                    icon: "music.note",
                    color: .orange,
                    title: "Musik (Automation)",
                    detail: "Tillåt Notchy att styra Apple Music och Spotify.",
                    actionTitle: "Öppna Automation"
                ) {
                    appState.mediaController.requestAutomationAccess()
                    SpotifyPermissionPrompter.openAutomationSettings()
                }

                onboardingRow(
                    icon: "location.fill",
                    color: .blue,
                    title: "Plats (väder)",
                    detail: "Krävs för lokalt väder i notchen.",
                    actionTitle: "Öppna Plats"
                ) {
                    openPrivacyPane("Privacy_LocationServices")
                }

                onboardingRow(
                    icon: "calendar",
                    color: .pink,
                    title: "Kalender",
                    detail: "Visar kommande händelser i kalenderläget.",
                    actionTitle: "Öppna Kalender"
                ) {
                    Task { await appState.calendarStore.requestAccessIfNeeded() }
                    openPrivacyPane("Privacy_Calendars")
                }

                onboardingRow(
                    icon: "bell.fill",
                    color: .indigo,
                    title: "Notifikationer",
                    detail: "Visar kvarvarande notiser från Notification Center.",
                    actionTitle: "Tillåt notiser"
                ) {
                    Task { await appState.notificationStore.requestAccessIfNeeded() }
                }
            }

            Spacer(minLength: 0)

            Button("Kom igång") {
                onComplete()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func onboardingRow(
        icon: String,
        color: Color,
        title: String,
        detail: String,
        actionTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button(actionTitle, action: action)
                    .font(.caption)
                    .buttonStyle(.link)
            }

            Spacer(minLength: 0)
        }
        .padding(10)
        .background {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.primary.opacity(0.05))
        }
    }

    private func openPrivacyPane(_ anchor: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)") {
            NSWorkspace.shared.open(url)
        }
    }
}
