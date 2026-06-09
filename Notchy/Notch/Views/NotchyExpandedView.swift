import SwiftUI

struct NotchyExpandedView: View {
    @EnvironmentObject private var appState: AppState

    var showFloatingSwitcher: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            ModeContentView(compact: appState.presentationMode == .notch)
                .frame(maxWidth: .infinity, alignment: .top)
                .fixedSize(horizontal: false, vertical: true)

            if appState.presentationMode == .notch {
                NotchModeSwitcherView()
                    .padding(.top, 10)
            } else if showFloatingSwitcher {
                ModeSwitcherView(showPresentationSwitcher: true)
                    .padding(.top, 10)
            }
        }
        .padding(.horizontal, 16)
    }
}
