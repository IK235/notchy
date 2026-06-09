import SwiftUI

struct ModeSwitcherView: View {
    @EnvironmentObject private var appState: AppState
    var showPresentationSwitcher: Bool = false

    var body: some View {
        HStack(spacing: 6) {
            if showPresentationSwitcher {
                presentationButtons
                divider
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(appState.preferences.enabledModesOrdered) { mode in
                        modeButton(mode)
                    }
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background {
            Capsule().fill(NotchyTheme.switcherBg)
        }
    }

    private var presentationButtons: some View {
        HStack(spacing: 2) {
            ForEach(PresentationMode.allCases) { mode in
                Button {
                    appState.selectPresentation(mode)
                } label: {
                    Image(systemName: mode.icon)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(
                            appState.presentationMode == mode ? Color.black : NotchyTheme.secondary
                        )
                        .frame(width: 26, height: 22)
                        .background {
                            if appState.presentationMode == mode {
                                Capsule().fill(NotchyTheme.primary.opacity(0.9))
                            }
                        }
                }
                .buttonStyle(.plain)
                .help(mode.title)
            }
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(NotchyTheme.tertiary)
            .frame(width: 1, height: 14)
    }

    private func modeButton(_ mode: NotchMode) -> some View {
        Button {
            appState.selectMode(mode)
        } label: {
            Image(systemName: mode.icon)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(appState.activeMode == mode ? Color.black : NotchyTheme.secondary)
                .frame(width: 26, height: 22)
                .background {
                    if appState.activeMode == mode {
                        Capsule().fill(mode.accentColor)
                    }
                }
        }
        .buttonStyle(.plain)
        .help("\(mode.title) — \(appState.hotkeyManager.binding(for: mode).displayString)")
    }
}
