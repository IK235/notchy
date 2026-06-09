import AppKit
import CoreGraphics

enum CollapsedNotchStyle: Equatable {
    /// Exakt fysisk notch — ikon/indikator.
    case compact
    /// NotchNook-lik "live island" — omslag, titel, visualizer.
    case liveIsland
}

struct NotchGeometry {
    let screen: NSScreen
    let notchWidth: CGFloat
    let notchHeight: CGFloat
    let hasNotch: Bool

    /// Synlig yta per sida (menyrandsvinge) — titel/omslag får inte ligga under kameran.
    static let liveIslandWingSlot: CGFloat = 118
    static let wingOverlap: CGFloat = 20

    static func primary() -> NotchGeometry? {
        let notchScreens = NSScreen.screens.filter { screen in
            let left = screen.auxiliaryTopLeftArea ?? .zero
            let right = screen.auxiliaryTopRightArea ?? .zero
            return left.width > 0 && right.width > 0
        }

        if let builtIn = notchScreens.first(where: isBuiltIn) {
            return NotchGeometry(screen: builtIn)
        }

        let mouseLocation = NSEvent.mouseLocation
        if let mouseScreen = NSScreen.screens.first(where: { NSMouseInRect(mouseLocation, $0.frame, false) }),
           notchScreens.contains(where: { $0 === mouseScreen }) {
            return NotchGeometry(screen: mouseScreen)
        }

        if let notchScreen = notchScreens.first {
            return NotchGeometry(screen: notchScreen)
        }

        guard let screen = NSScreen.main else { return nil }
        return NotchGeometry(screen: screen)
    }

    private static func isBuiltIn(_ screen: NSScreen) -> Bool {
        guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
            return false
        }
        return CGDisplayIsBuiltin(CGDirectDisplayID(number.uint32Value)) != 0
    }

    init(screen: NSScreen) {
        self.screen = screen

        let leftArea = screen.auxiliaryTopLeftArea ?? .zero
        let rightArea = screen.auxiliaryTopRightArea ?? .zero

        if leftArea.width > 0, rightArea.width > 0 {
            hasNotch = true
            notchWidth = screen.frame.width - leftArea.width - rightArea.width
            notchHeight = max(leftArea.height, rightArea.height)
        } else {
            hasNotch = false
            notchWidth = 200
            notchHeight = 32
        }
    }

    func collapsedFrame(style: CollapsedNotchStyle) -> NSRect {
        centeredFrame(
            width: collapsedWidth(style: style),
            height: collapsedHeight(style: style)
        )
    }

    var collapsedFrame: NSRect {
        collapsedFrame(style: .compact)
    }

    func expandedFrame(width: CGFloat, height: CGFloat) -> NSRect {
        centeredFrame(width: width, height: height)
    }

    func collapsedWidth(style: CollapsedNotchStyle) -> CGFloat {
        switch style {
        case .compact:
            return hasNotch ? notchWidth + Self.wingOverlap * 2 + 4 : 200
        case .liveIsland:
            return hasNotch ? notchWidth + Self.liveIslandWingSlot * 2 : 240
        }
    }

    func collapsedHeight(style: CollapsedNotchStyle) -> CGFloat {
        switch style {
        case .compact:
            return hasNotch ? notchHeight : 34
        case .liveIsland:
            return hasNotch ? max(notchHeight + 2, 36) : 36
        }
    }

    func collapsedHoverZone(style: CollapsedNotchStyle) -> NSRect {
        collapsedFrame(style: style).insetBy(dx: -10, dy: -8)
    }

    private func centeredFrame(width: CGFloat, height: CGFloat) -> NSRect {
        let screenFrame = screen.frame
        return NSRect(
            x: screenFrame.midX - width / 2,
            y: screenFrame.maxY - height,
            width: width,
            height: height
        )
    }
}
