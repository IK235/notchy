import SwiftUI

/// Kompakt lägesrad direkt på notchen — byt läge utan menyrad.
struct NotchModeSwitcherView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 2) {
                ForEach(appState.preferences.enabledModesOrdered) { mode in
                    Button {
                        appState.selectMode(mode)
                    } label: {
                        Image(systemName: mode.icon)
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(appState.activeMode == mode ? Color.black : NotchyTheme.secondary)
                            .frame(width: 22, height: 20)
                            .background {
                                if appState.activeMode == mode {
                                    Capsule().fill(mode.accentColor)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .help(mode.title)
                }
            }
            .padding(.horizontal, 2)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background {
            Capsule().fill(NotchyTheme.switcherBg)
        }
    }
}
