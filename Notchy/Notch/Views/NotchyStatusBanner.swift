import SwiftUI

struct NotchyStatusBanner: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(spacing: 4) {
            if mediaController.isAutomationDenied,
               mediaController.availableSource() != nil {
                banner(
                    message: "Notchy saknar Automation för Spotify/Music — kontrollera i Systeminställningar",
                    actionTitle: "Öppna inställningar"
                ) {
                    mediaController.recheckAutomationAccess()
                    SpotifyPermissionPrompter.openAutomationSettings()
                }
            } else if let error = mediaController.lastError,
                      appState.activeMode == .music,
                      shouldShowMediaError(error) {
                banner(message: error, actionTitle: "Försök igen") {
                    mediaController.requestAutomationAccess()
                    mediaController.refresh()
                }
            } else if let update = appState.updateChecker.availableUpdate {
                banner(
                    message: "Notchy \(update.manifest.version) finns tillgänglig",
                    actionTitle: "Ladda ner"
                ) {
                    if let url = URL(string: update.manifest.downloadURL) {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
        }
    }

    private var mediaController: MediaController { appState.mediaController }

    private func shouldShowMediaError(_ message: String) -> Bool {
        let lower = message.lowercased()
        if lower.contains("tomt svar") { return false }
        if lower.contains("empty") { return false }
        return true
    }

    private func banner(message: String, actionTitle: String, action: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 10))
                .foregroundStyle(.orange)
            Text(message)
                .font(.system(size: 10))
                .foregroundStyle(NotchyTheme.secondary)
                .lineLimit(2)
            Spacer(minLength: 0)
            Button(actionTitle, action: action)
                .font(.system(size: 10, weight: .medium))
                .buttonStyle(.link)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.orange.opacity(0.12))
        }
    }
}
