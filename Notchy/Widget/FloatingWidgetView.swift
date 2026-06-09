import SwiftUI

struct FloatingWidgetView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        NotchyExpandedView(showFloatingSwitcher: true)
            .frame(width: appState.expandedSize.width, height: appState.expandedSize.height)
            .background {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(NotchyTheme.background)
                    .shadow(color: .black.opacity(0.4), radius: 18, y: 8)
            }
    }
}
