import SwiftUI

struct NotchContentView: View {
    @EnvironmentObject private var appState: AppState

    private var isExpanded: Bool { appState.isNotchExpanded }
    private var metrics: NotchLayoutMetrics { appState.notchMetrics }
    private var collapsedStyle: CollapsedNotchStyle { appState.collapsedNotchStyle }

    var body: some View {
        innerContent
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .animation(NotchAnimation.expandSpring, value: isExpanded)
            .animation(.easeInOut(duration: 0.22), value: collapsedStyle)
    }

    private var innerContent: some View {
        ZStack(alignment: isExpanded ? .bottom : .center) {
            if isExpanded {
                expandedBackground
            } else {
                collapsedBackground
            }

            VStack(spacing: 6) {
                if isExpanded {
                    NotchyStatusBanner()
                        .padding(.horizontal, 12)
                        .padding(.top, metrics.hasNotch ? metrics.notchHeight + 2 : 6)
                }

                if isExpanded {
                    NotchyExpandedView()
                        .padding(.bottom, 14)
                        .padding(.top, metrics.hasNotch && appState.mediaController.isAutomationDenied ? 0 : 4)
                        .padding(.horizontal, 4)
                        .transition(
                            .asymmetric(
                                insertion: .opacity.combined(with: .scale(scale: 0.97, anchor: .top)),
                                removal: .opacity
                            )
                        )
                } else {
                    CollapsedNotchView(
                        mediaController: appState.mediaController,
                        style: collapsedStyle
                    )
                    .transition(.identity)
                }
            }
        }
    }

    @ViewBuilder
    private var collapsedBackground: some View {
        switch collapsedStyle {
        case .compact:
            if metrics.hasNotch {
                PhysicalNotchShape(bottomCornerRadius: 8)
                    .fill(Color.black)
                    .frame(width: metrics.notchWidth)
            } else {
                CollapsedPillShape(bottomCornerRadius: 16)
                    .fill(Color.black)
            }
        case .liveIsland:
            CollapsedPillShape(bottomCornerRadius: 14)
                .fill(Color.black)
                .shadow(color: .black.opacity(0.45), radius: 8, y: 3)
        }
    }

    @ViewBuilder
    private var expandedBackground: some View {
        if metrics.hasNotch {
            MacBookNotchShape(
                cutoutWidth: metrics.notchWidth,
                cutoutDepth: metrics.notchHeight,
                bottomCornerRadius: 24
            )
            .fill(Color.black)
        } else {
            CollapsedPillShape(bottomCornerRadius: 24)
                .fill(Color.black)
        }
    }
}
