import AppKit

@MainActor
enum SpotifyPermissionPrompter {
    private static let dismissedKey = "notchy.spotify.prompt.dismissed"

    static func promptIfNeeded(mediaController: MediaController) {
        guard !UserDefaults.standard.bool(forKey: dismissedKey) else { return }
        mediaController.recheckAutomationAccess()
        guard mediaController.isAutomationDenied else { return }

        showAlert(mediaController: mediaController)
    }

    static func showAlert(mediaController: MediaController? = nil) {
        if let mediaController {
            mediaController.recheckAutomationAccess()
            guard mediaController.isAutomationDenied else { return }
        }

        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = "Notchy behöver tillgång till Spotify"
        alert.informativeText = """
        Efter varje ombyggnad av appen måste macOS godkänna Notchy igen (ny signatur).

        Gå till Systeminställningar → Integritet och säkerhet → Automation → Notchy → Spotify.

        Om det redan är på: stäng Notchy helt (⌘Q) och starta om från Applications.
        """
        alert.addButton(withTitle: "Öppna inställningar")
        alert.addButton(withTitle: "Visa inte igen")

        NSApp.activate(ignoringOtherApps: true)

        if alert.runModal() == .alertFirstButtonReturn {
            openAutomationSettings()
        } else {
            UserDefaults.standard.set(true, forKey: dismissedKey)
        }
    }

    static func openAutomationSettings() {
        let urls = [
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Automation",
            "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation",
        ]
        for raw in urls {
            if let url = URL(string: raw), NSWorkspace.shared.open(url) {
                return
            }
        }
    }
}
