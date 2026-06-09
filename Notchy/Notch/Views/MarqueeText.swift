import SwiftUI

/// Rullande titel — karusell inom sin egen ruta (klipps hårt).
struct MarqueeText: View {
    let text: String
    var font: Font = .system(size: 11.5, weight: .medium)
    var color: Color = NotchyTheme.primary
    var gap: CGFloat = 24
    var pointsPerSecond: Double = 20

    @State private var textWidth: CGFloat = 0
    @State private var containerWidth: CGFloat = 0
    @State private var cycleStart = Date()

    private var shouldScroll: Bool {
        textWidth > containerWidth + 2 && containerWidth > 0 && !text.isEmpty
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                if shouldScroll {
                    TimelineView(.animation(minimumInterval: 1 / 60)) { context in
                        let loop = textWidth + gap
                        let duration = max(Double(loop) / pointsPerSecond, 2.0)
                        let phase = context.date
                            .timeIntervalSince(cycleStart)
                            .truncatingRemainder(dividingBy: duration) / duration

                        HStack(spacing: gap) {
                            textLabel
                            textLabel
                        }
                        .offset(x: -phase * loop)
                    }
                } else {
                    textLabel
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .leading)
            .clipped()
            .onAppear { containerWidth = geo.size.width }
            .onChange(of: geo.size.width) { _, width in
                containerWidth = width
            }
        }
        .frame(height: 14)
        .clipped()
        .onChange(of: text) { _, _ in
            cycleStart = Date()
        }
    }

    private var textLabel: some View {
        Text(text)
            .font(font)
            .foregroundStyle(color)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { textWidth = proxy.size.width }
                        .onChange(of: proxy.size.width) { _, width in
                            textWidth = width
                        }
                        .onChange(of: text) { _, _ in
                            textWidth = proxy.size.width
                        }
                }
            }
    }
}
