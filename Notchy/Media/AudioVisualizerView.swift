import SwiftUI

struct AudioVisualizerView: View {
    let isAnimating: Bool
    var barCount: Int = 3
    var color: Color = .orange

    @State private var heights: [CGFloat] = []

    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(0..<barCount, id: \.self) { index in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(color)
                    .frame(width: 3, height: barHeight(at: index))
            }
        }
        .onAppear {
            heights = (0..<barCount).map { _ in CGFloat.random(in: 0.3...1.0) }
        }
        .onReceive(Timer.publish(every: 0.15, on: .main, in: .common).autoconnect()) { _ in
            guard isAnimating else { return }
            withAnimation(.easeInOut(duration: 0.15)) {
                heights = (0..<barCount).map { _ in CGFloat.random(in: 0.25...1.0) }
            }
        }
    }

    private func barHeight(at index: Int) -> CGFloat {
        let maxHeight: CGFloat = 16
        let fraction = heights.indices.contains(index) ? heights[index] : 0.5
        return isAnimating ? maxHeight * fraction : maxHeight * 0.3
    }
}
