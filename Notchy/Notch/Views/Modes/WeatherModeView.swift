import AppKit
import SwiftUI

struct WeatherModeView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        let store = appState.weatherStore
        let weather = store.weather

        if !store.accessGranted {
            VStack(spacing: 8) {
                Text(store.statusMessage)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.5))
                HStack(spacing: 12) {
                    Button("Tillåt plats") { store.refresh() }
                        .font(.system(size: 11, weight: .medium))
                        .buttonStyle(.plain)
                        .foregroundStyle(.blue)
                    Button("Öppna inställningar") { openLocationSettings() }
                        .font(.system(size: 11))
                        .buttonStyle(.plain)
                        .foregroundStyle(NotchyTheme.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        } else {
        HStack(spacing: 16) {
            Image(systemName: weather.symbol)
                .font(.system(size: 28))
                .foregroundStyle(.blue)
                .symbolRenderingMode(.multicolor)

            VStack(alignment: .leading, spacing: 2) {
                Text(weather.temperatureFormatted)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(NotchyTheme.primary)
                Text(weather.condition)
                    .font(.system(size: 12))
                    .foregroundStyle(NotchyTheme.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(weather.locationName)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(NotchyTheme.secondary)
                Button("Uppdatera") { store.refresh() }
                    .font(.system(size: 10))
                    .buttonStyle(.plain)
                    .foregroundStyle(NotchyTheme.accent)
            }
        }
        }
    }

    private func openLocationSettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices")!
        NSWorkspace.shared.open(url)
    }
}
