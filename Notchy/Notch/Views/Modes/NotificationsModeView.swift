import SwiftUI

struct NotificationsModeView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Notifikationer")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(NotchyTheme.secondary)
                Spacer()
                if !appState.notificationStore.notifications.isEmpty {
                    Button("Rensa") {
                        Task { await appState.notificationStore.clearAll() }
                    }
                    .font(.system(size: 10))
                    .buttonStyle(.plain)
                    .foregroundStyle(NotchyTheme.tertiary)
                }
            }

            if appState.notificationStore.notifications.isEmpty {
                Text(
                    appState.notificationStore.statusMessage.isEmpty
                        ? "Inga notifikationer"
                        : appState.notificationStore.statusMessage
                )
                .font(.system(size: 12))
                .foregroundStyle(NotchyTheme.tertiary)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 12)
            } else {
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(appState.notificationStore.notifications) { notification in
                            notificationRow(notification)
                        }
                    }
                }
                .frame(maxHeight: 90)
            }
        }
    }

    private func notificationRow(_ notification: NotchyNotification) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(Color.indigo)
                .frame(width: 8, height: 8)
                .padding(.top, 4)

            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(notification.appName)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(NotchyTheme.tertiary)
                        .lineLimit(1)
                    Spacer()
                    Text(notification.timeLabel)
                        .font(.system(size: 9))
                        .foregroundStyle(NotchyTheme.tertiary)
                }
                Text(notification.title.isEmpty ? notification.preview : notification.title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(NotchyTheme.primary)
                    .lineLimit(notification.title.isEmpty ? 2 : 1)
                if !notification.title.isEmpty {
                    Text(notification.preview)
                        .font(.system(size: 10))
                        .foregroundStyle(NotchyTheme.secondary)
                        .lineLimit(2)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background {
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.white.opacity(0.06))
        }
    }
}
