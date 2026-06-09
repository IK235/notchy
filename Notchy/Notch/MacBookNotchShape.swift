import SwiftUI

/// Form som omsluter MacBook-notchen — transparent utskärning ovan så kameran syns.
struct MacBookNotchShape: Shape {
    var cutoutWidth: CGFloat
    var cutoutDepth: CGFloat
    var bottomCornerRadius: CGFloat
    var innerCornerRadius: CGFloat = 6

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(bottomCornerRadius, cutoutDepth) }
        set {
            bottomCornerRadius = newValue.first
            cutoutDepth = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        guard cutoutWidth > 0, cutoutWidth < rect.width else {
            return RoundedRectangle(cornerRadius: bottomCornerRadius, style: .continuous).path(in: rect)
        }

        let cutoutLeft = rect.midX - cutoutWidth / 2
        let cutoutRight = rect.midX + cutoutWidth / 2
        let cutoutBottom = min(rect.minY + cutoutDepth, rect.maxY)
        let r = bottomCornerRadius
        let ir = innerCornerRadius

        var path = Path()

        // Nederkant vänster → höger
        path.move(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.maxY - r),
            control: CGPoint(x: rect.maxX, y: rect.maxY)
        )

        // Höger kant upp till utskärning
        path.addLine(to: CGPoint(x: rect.maxX, y: cutoutBottom + ir))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - ir, y: cutoutBottom),
            control: CGPoint(x: rect.maxX, y: cutoutBottom)
        )
        path.addLine(to: CGPoint(x: cutoutRight + ir, y: cutoutBottom))
        path.addQuadCurve(
            to: CGPoint(x: cutoutRight, y: cutoutBottom - ir),
            control: CGPoint(x: cutoutRight, y: cutoutBottom)
        )
        path.addLine(to: CGPoint(x: cutoutRight, y: rect.minY + ir))
        path.addQuadCurve(
            to: CGPoint(x: cutoutRight - ir, y: rect.minY),
            control: CGPoint(x: cutoutRight, y: rect.minY)
        )
        path.addLine(to: CGPoint(x: cutoutLeft + ir, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: cutoutLeft, y: rect.minY + ir),
            control: CGPoint(x: cutoutLeft, y: rect.minY)
        )
        path.addLine(to: CGPoint(x: cutoutLeft, y: cutoutBottom - ir))
        path.addQuadCurve(
            to: CGPoint(x: cutoutLeft - ir, y: cutoutBottom),
            control: CGPoint(x: cutoutLeft, y: cutoutBottom)
        )
        path.addLine(to: CGPoint(x: rect.minX + ir, y: cutoutBottom))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: cutoutBottom + ir),
            control: CGPoint(x: rect.minX, y: cutoutBottom)
        )
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - r))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + r, y: rect.maxY),
            control: CGPoint(x: rect.minX, y: rect.maxY)
        )

        path.closeSubpath()
        return path
    }
}
