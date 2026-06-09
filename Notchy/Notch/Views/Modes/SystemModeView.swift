import SwiftUI

struct SystemModeView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 20) {
                statBlock(
                    icon: appState.systemInfoStore.batteryIcon,
                    label: "Batteri",
                    value: "\(appState.systemInfoStore.batteryLevel)%",
                    color: appState.systemInfoStore.isCharging ? .green : .white
                )

                statBlock(
                    icon: "memorychip",
                    label: "Minne",
                    value: String(format: "%.1f GB", appState.systemInfoStore.memoryUsedGB),
                    color: .blue
                )

                statBlock(
                    icon: "internaldrive",
                    label: "Totalt",
                    value: String(format: "%.0f GB", appState.systemInfoStore.memoryTotalGB),
                    color: .white.opacity(0.6)
                )
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.12)).frame(height: 4)
                    Capsule()
                        .fill(Color.green)
                        .frame(width: geo.size.width * appState.systemInfoStore.memoryProgress, height: 4)
                }
            }
            .frame(height: 4)
        }
    }

    private func statBlock(icon: String, label: String, value: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundStyle(color)
            Text(value)
                .font(.system(size: 14, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white)
            Text(label)
                .font(.system(size: 9))
                .foregroundStyle(.white.opacity(0.4))
        }
        .frame(maxWidth: .infinity)
    }
}
