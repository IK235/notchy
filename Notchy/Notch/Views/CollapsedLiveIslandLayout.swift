import SwiftUI

/// NotchNook-layout: vänster vinge | kamera | höger vinge.
struct CollapsedLiveIslandLayout<Left: View, Right: View>: View {
    let metrics: NotchLayoutMetrics
    @ViewBuilder var left: () -> Left
    @ViewBuilder var right: () -> Right

    var body: some View {
        HStack(spacing: 0) {
            left()
                .padding(.leading, 10)
                .frame(width: metrics.liveIslandWingSlot, alignment: .leading)
                .clipped()

            Color.clear
                .frame(width: metrics.notchWidth)

            right()
                .padding(.trailing, 10)
                .frame(width: metrics.liveIslandWingSlot, alignment: .trailing)
                .clipped()
        }
        .clipped()
    }
}

struct CollapsedModeIcon: View {
    let systemName: String
    var color: Color = NotchyTheme.primary
    var size: CGFloat = 22

    var body: some View {
        RoundedRectangle(cornerRadius: 5, style: .continuous)
            .fill(color.opacity(0.18))
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: systemName)
                    .font(.system(size: size * 0.45, weight: .semibold))
                    .foregroundStyle(color)
            }
    }
}

struct CollapsedIslandTextSlot: View {
    let icon: CollapsedModeIcon
    let text: String
    var slotWidth: CGFloat

    var body: some View {
        HStack(spacing: 6) {
            icon
            MarqueeText(text: text)
                .frame(width: max(slotWidth - 22 - 6, 20), alignment: .leading)
                .clipped()
        }
    }
}
