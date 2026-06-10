import AppKit
import SwiftUI

/// Delad layout-info från skärmens notch.
struct NotchLayoutMetrics: Equatable {
    var notchWidth: CGFloat = 185
    var notchHeight: CGFloat = 32
    var hasNotch: Bool = true
    var leftMenuBarWidth: CGFloat = 0
    var rightMenuBarWidth: CGFloat = 0
    var wingOverlap: CGFloat = 20
    var liveIslandWingSlot: CGFloat = 118

    static func from(_ geometry: NotchGeometry) -> NotchLayoutMetrics {
        let left = geometry.screen.auxiliaryTopLeftArea ?? .zero
        let right = geometry.screen.auxiliaryTopRightArea ?? .zero
        return NotchLayoutMetrics(
            notchWidth: geometry.notchWidth,
            notchHeight: geometry.notchHeight,
            hasNotch: geometry.hasNotch,
            leftMenuBarWidth: left.width,
            rightMenuBarWidth: right.width,
            wingOverlap: NotchGeometry.wingOverlap,
            liveIslandWingSlot: NotchGeometry.liveIslandWingSlot
        )
    }
}

enum NotchAnimation {
    static let expandDuration: TimeInterval = 0.14
    static let collapseDuration: TimeInterval = 0.10
    static let collapseDelay: TimeInterval = 0.0
    /// Kort fördröjning så klick på play i ihopfällt läge hinner registreras före expand.
    static let hoverExpandDelay: TimeInterval = 0.05
    /// Direkt expand om musen nyss lämnade notchen.
    static let hoverReenterWindow: TimeInterval = 0.5
    static let hoverPollInterval: TimeInterval = 0.05

    static var expandTiming: CAMediaTimingFunction {
        CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
    }

    static var collapseTiming: CAMediaTimingFunction {
        CAMediaTimingFunction(controlPoints: 0.4, 0.0, 0.68, 0.2)
    }

    static var expandSpring: Animation {
        .spring(response: 0.17, dampingFraction: 0.86, blendDuration: 0)
    }

    static var collapseSpring: Animation {
        .spring(response: 0.11, dampingFraction: 0.94, blendDuration: 0)
    }
}
