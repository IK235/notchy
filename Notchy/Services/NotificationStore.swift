import AppKit
import Combine
import Foundation
import UserNotifications

struct NotchyNotification: Identifiable, Equatable {
    let id: String
    let title: String
    let body: String
    let appName: String
    let date: Date

    var preview: String {
        if !body.isEmpty { return body }
        if !title.isEmpty { return title }
        return appName
    }

    var timeLabel: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}

@MainActor
final class NotificationStore: ObservableObject {
    @Published private(set) var notifications: [NotchyNotification] = []
    @Published private(set) var accessGranted = false
    @Published private(set) var statusMessage = ""

    private var refreshTimer: Timer?

    func startMonitoring() {
        Task { await requestAccessIfNeeded() }
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.refresh()
            }
        }
    }

    func stopMonitoring() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func requestAccessIfNeeded() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        accessGranted = settings.authorizationStatus == .authorized
        if settings.authorizationStatus == .notDetermined {
            do {
                accessGranted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])
            } catch {
                accessGranted = false
            }
        }
        await refresh()
    }

    func refresh() async {
        let delivered = await UNUserNotificationCenter.current().deliveredNotifications()
        notifications = delivered
            .sorted { $0.date > $1.date }
            .prefix(8)
            .map { notification in
                let content = notification.request.content
                return NotchyNotification(
                    id: notification.request.identifier,
                    title: content.title.isEmpty ? "Notifikation" : content.title,
                    body: content.body,
                    appName: appName(from: notification),
                    date: notification.date
                )
            }

        if notifications.isEmpty {
            statusMessage = accessGranted ? "Inga notifikationer just nu" : "Tillåt notifikationer i inställningar"
        } else {
            statusMessage = ""
        }
    }

    func clearAll() async {
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
        await refresh()
    }

    func dismiss(_ notification: NotchyNotification) async {
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [notification.id])
        await refresh()
    }

    private func appName(from notification: UNNotification) -> String {
        let content = notification.request.content
        let userInfo = content.userInfo

        for key in ["appName", "bundleIdentifier", "bundleID", "CFBundleIdentifier"] {
            if let value = userInfo[key] as? String, !value.isEmpty {
                return displayName(forBundleIdentifier: value) ?? value
            }
        }

        if let thread = content.threadIdentifier.split(separator: ".").first,
           let name = displayName(forBundleIdentifier: String(thread)) {
            return name
        }

        if !content.subtitle.isEmpty {
            return content.subtitle
        }

        if !content.title.isEmpty, content.body.isEmpty {
            return content.title
        }

        return "Notifikation"
    }

    private func displayName(forBundleIdentifier bundleID: String) -> String? {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID),
           let bundle = Bundle(url: url) {
            return bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
                ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
        }
        return bundleID.split(separator: ".").last.map(String.init)?.capitalized
    }
}
