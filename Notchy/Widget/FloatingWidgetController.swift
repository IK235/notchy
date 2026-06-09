import AppKit
import Combine
import SwiftUI

final class FloatingWidgetPanel: NSPanel {
    override init(
        contentRect: NSRect,
        styleMask style: NSWindow.StyleMask,
        backing backingStoreType: NSWindow.BackingStoreType,
        defer flag: Bool
    ) {
        super.init(contentRect: contentRect, styleMask: style, backing: backingStoreType, defer: flag)

        isFloatingPanel = true
        isOpaque = false
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        backgroundColor = .clear
        isMovableByWindowBackground = true
        hasShadow = false
        hidesOnDeactivate = false

        collectionBehavior = [
            .fullScreenAuxiliary,
            .canJoinAllSpaces,
            .ignoresCycle,
        ]

        isReleasedWhenClosed = false
        level = .floating
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class FloatingWidgetController {
    private let appState: AppState
    private var panel: FloatingWidgetPanel?
    private var cancellables = Set<AnyCancellable>()

    private static let positionXKey = "notchy.widget.position.x"
    private static let positionYKey = "notchy.widget.position.y"

    init(appState: AppState) {
        self.appState = appState
    }

    func start() {
        observePresentation()

        appState.$activeMode
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.resizePanel()
            }
            .store(in: &cancellables)

        applyPresentation(appState.presentationMode)
    }

    func stop() {
        savePosition()
        panel?.close()
        panel = nil
        cancellables.removeAll()
    }

    private func observePresentation() {
        appState.$presentationMode
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] mode in
                self?.applyPresentation(mode)
            }
            .store(in: &cancellables)
    }

    private func applyPresentation(_ mode: PresentationMode) {
        switch mode {
        case .notch:
            hide()
        case .floating:
            show()
        }
    }

    private func show() {
        if panel == nil {
            createPanel()
        }
        resizePanel()
        panel?.orderFrontRegardless()
    }

    private func hide() {
        savePosition()
        panel?.orderOut(nil)
    }

    private func createPanel() {
        let size = panelSize(for: appState.activeMode)
        let origin = savedOrigin(defaultSize: size)
        let frame = NSRect(origin: origin, size: size)

        let widgetPanel = FloatingWidgetPanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        let content = NSHostingView(
            rootView: FloatingWidgetView()
                .environmentObject(appState)
        )
        content.frame = NSRect(origin: .zero, size: size)
        content.autoresizingMask = [.width, .height]
        widgetPanel.contentView = content
        widgetPanel.setFrame(frame, display: true)

        panel = widgetPanel
    }

    private func resizePanel() {
        guard let panel else { return }
        var frame = panel.frame
        frame.size = panelSize(for: appState.activeMode)
        panel.setFrame(frame, display: true)
    }

    private func panelSize(for mode: NotchMode) -> NSSize {
        let size = mode.expandedSize(for: appState.presentationMode)
        return NSSize(width: size.width, height: size.height)
    }

    private func savedOrigin(defaultSize: NSSize) -> NSPoint {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: Self.positionXKey) != nil {
            return NSPoint(
                x: defaults.double(forKey: Self.positionXKey),
                y: defaults.double(forKey: Self.positionYKey)
            )
        }
        guard let screen = NSScreen.screens.first(where: {
            let left = $0.auxiliaryTopLeftArea ?? .zero
            let right = $0.auxiliaryTopRightArea ?? .zero
            return left.width > 0 && right.width > 0
        }) ?? NSScreen.main else { return .zero }

        return NSPoint(
            x: screen.visibleFrame.maxX - defaultSize.width - 24,
            y: screen.visibleFrame.maxY - defaultSize.height - 24
        )
    }

    private func savePosition() {
        guard let frame = panel?.frame else { return }
        UserDefaults.standard.set(frame.origin.x, forKey: Self.positionXKey)
        UserDefaults.standard.set(frame.origin.y, forKey: Self.positionYKey)
    }
}
