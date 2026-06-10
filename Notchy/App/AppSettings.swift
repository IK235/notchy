import Foundation

enum AppSettings {
    private static let onboardingKey = "notchy.onboarding.completed"

    static let showOnboardingNotification = Notification.Name("notchy.showOnboarding")
    static let showSettingsNotification = Notification.Name("notchy.showSettings")

    static var hasCompletedOnboarding: Bool {
        get { UserDefaults.standard.bool(forKey: onboardingKey) }
        set { UserDefaults.standard.set(newValue, forKey: onboardingKey) }
    }

    static var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.4.0"
    }
}
