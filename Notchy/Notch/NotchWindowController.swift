import AppKit
import Combine
import SwiftUI

@MainActor
final class NotchWindowController {
    private let appState: AppState
    private var panel: NotchPanel?
    private var collapseTask: Task<Void, Never>?
    private var hoverExpandTask: Task<Void, Never>?
    private var hoverTimer: Timer?
    private var localMouseDownMonitor: Any?
    private var localMouseUpMonitor: Any?
    private var screenObserver: NSObjectProtocol?
    private var cancellables = Set<AnyCancellable>()

    private var canExpand = true
    private var pinExpandedInteraction = false
    private var suppressCollapseUntil: Date?
    private var isAnimatingResize = false
    private var lastHoverExit = Date.distantPast
    private var cachedGeometry: NotchGeometry?
    private var cachedHoverZone: NSRect = .zero
    private var cachedCollapsedStyle: CollapsedNotchStyle = .compact

    init(appState: AppState) {
        self.appState = appState
    }

    func start() {
        rebuildPanel()
        observeState()
        startHoverTracking()

        appState.$presentationMode
            .receive(on: DispatchQueue.main)
            .sink { [weak self] mode in
                self?.updateVisibility(for: mode)
            }
            .store(in: &cancellables)

        updateVisibility(for: appState.presentationMode)

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.rebuildPanel()
            }
        }
    }

    func stop() {
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
        cancellables.removeAll()
        collapseTask?.cancel()
        collapseTask = nil
        hoverExpandTask?.cancel()
        hoverExpandTask = nil
        stopHoverTracking()
        panel?.close()
        panel = nil
    }

    func bringToFront() {
        guard appState.presentationMode == .notch, let panel else { return }
        panel.orderFrontRegardless()
    }

    private func observeState() {
        appState.$activeMode
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.onActiveModeChanged()
                self?.onCollapsedStyleChanged()
            }
            .store(in: &cancellables)

        appState.$presentationMode
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.resizeForCurrentState(animated: true)
            }
            .store(in: &cancellables)

        appState.mediaController.$nowPlaying
            .map { "\($0.source.displayName)|\($0.trackKey)" }
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.onCollapsedStyleChanged()
            }
            .store(in: &cancellables)

        appState.$pinExpanded
            .receive(on: DispatchQueue.main)
            .sink { [weak self] pinned in
                if pinned {
                    self?.focusNotchPanel(activateApp: true)
                }
            }
            .store(in: &cancellables)

        appState.footballStore.$detail
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.resizeForCurrentState(animated: true)
            }
            .store(in: &cancellables)

        appState.footballStore.$contentTab
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.resizeForCurrentState(animated: true)
            }
            .store(in: &cancellables)

        appState.footballStore.$standingGroups
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.resizeForCurrentState(animated: true)
            }
            .store(in: &cancellables)
    }

    private func onCollapsedStyleChanged() {
        guard !appState.isNotchExpanded else { return }
        guard let panel, let geometry = refreshCachedGeometry() else { return }
        let target = geometry.collapsedFrame(style: appState.collapsedNotchStyle)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.18
            context.timingFunction = NotchAnimation.expandTiming
            panel.animator().setFrame(target, display: true)
        }
    }

    @discardableResult
    private func refreshCachedGeometry() -> NotchGeometry? {
        guard let geometry = NotchGeometry.primary() else {
            cachedGeometry = nil
            return nil
        }
        cachedGeometry = geometry
        cachedCollapsedStyle = appState.collapsedNotchStyle
        cachedHoverZone = geometry.collapsedHoverZone(style: cachedCollapsedStyle)
        return geometry
    }

    private func resolvedCollapsedFrame(for geometry: NotchGeometry? = nil) -> NSRect {
        let geo = geometry ?? cachedGeometry ?? NotchGeometry.primary()
        return geo?.collapsedFrame(style: appState.collapsedNotchStyle)
            ?? .zero
    }

    private func onActiveModeChanged() {
        guard appState.isNotchExpanded else { return }
        lockExpandedInteraction()
        resizeForCurrentState(animated: true)
    }

    private func updateVisibility(for mode: PresentationMode) {
        guard let panel else { return }
        if mode == .notch {
            panel.orderFrontRegardless()
        } else {
            appState.isNotchExpanded = false
            pinExpandedInteraction = false
            panel.orderOut(nil)
        }
    }

    private func rebuildPanel() {
        panel?.close()
        panel = nil
        canExpand = true
        pinExpandedInteraction = false

        guard let geometry = refreshCachedGeometry() else { return }
        appState.notchMetrics = NotchLayoutMetrics.from(geometry)

        let frame = resolvedCollapsedFrame(for: geometry)
        let notchPanel = NotchPanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        let contentView = NotchHostingView(
            rootView: NotchContentView()
                .environmentObject(appState)
        )
        contentView.frame = NSRect(origin: .zero, size: frame.size)
        contentView.autoresizingMask = [.width, .height]
        notchPanel.contentView = contentView
        notchPanel.setFrame(frame, display: true)

        if appState.presentationMode == .notch {
            notchPanel.orderFrontRegardless()
        }

        panel = notchPanel
        appState.isNotchExpanded = false
    }

    // MARK: - Hover

    private func startHoverTracking() {
        hoverTimer?.invalidate()
        let timer = Timer(timeInterval: NotchAnimation.hoverPollInterval, repeats: true) { [weak self] _ in
            self?.evaluateHover()
        }
        RunLoop.main.add(timer, forMode: .common)
        hoverTimer = timer

        localMouseDownMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
            MainActor.assumeIsolated {
                self?.handleMouseDown()
            }
            return event
        }

        localMouseUpMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseUp]) { [weak self] event in
            MainActor.assumeIsolated {
                self?.handleMouseUp()
            }
            return event
        }
    }

    private func stopHoverTracking() {
        hoverTimer?.invalidate()
        hoverTimer = nil
        if let localMouseDownMonitor {
            NSEvent.removeMonitor(localMouseDownMonitor)
            self.localMouseDownMonitor = nil
        }
        if let localMouseUpMonitor {
            NSEvent.removeMonitor(localMouseUpMonitor)
            self.localMouseUpMonitor = nil
        }
    }

    private func handleMouseDown() {
        guard let panel, let geometry = NotchGeometry.primary() else { return }
        let mouse = NSEvent.mouseLocation
        guard panel.frame.insetBy(dx: -12, dy: -12).contains(mouse) else { return }

        lockExpandedInteraction()
        focusNotchPanel(activateApp: true)

        if !appState.isNotchExpanded,
           appState.activeMode == .music,
           collapsedMusicPlayZone(in: geometry).contains(mouse) {
            hoverExpandTask?.cancel()
            hoverExpandTask = nil
            canExpand = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { [weak self] in
                self?.canExpand = true
            }
        }
    }

    private func collapsedMusicPlayZone(in geometry: NotchGeometry) -> NSRect {
        let frame = geometry.collapsedFrame(style: appState.collapsedNotchStyle)
        switch appState.collapsedNotchStyle {
        case .liveIsland:
            let wing = NotchGeometry.liveIslandWingSlot + 10
            return NSRect(x: frame.maxX - wing, y: frame.minY, width: wing, height: frame.height)
        case .compact:
            return NSRect(x: frame.midX, y: frame.minY, width: frame.width / 2, height: frame.height)
        }
    }

    private func focusNotchPanel(activateApp: Bool) {
        guard appState.presentationMode == .notch else { return }
        panel?.makeKeyAndOrderFront(nil)
        if activateApp {
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    private func handleMouseUp() {
        // Behåll låset — släpps först när musen lämnar panelen.
    }

    private func lockExpandedInteraction() {
        collapseTask?.cancel()
        collapseTask = nil
        pinExpandedInteraction = true
        suppressCollapseUntil = Date().addingTimeInterval(0.12)
    }

    private func shouldKeepOpen(mouse: NSPoint, panelFrame: NSRect) -> Bool {
        if isAnimatingResize { return true }
        if let until = suppressCollapseUntil, Date() < until { return true }

        let inside = panelFrame.insetBy(dx: -8, dy: -6).contains(mouse)
        if pinExpandedInteraction && inside { return true }
        if pinExpandedInteraction && !inside {
            pinExpandedInteraction = false
        }
        return inside
    }

    private func evaluateHover() {
        guard appState.presentationMode == .notch, let panel else { return }

        if cachedGeometry == nil || cachedCollapsedStyle != appState.collapsedNotchStyle {
            refreshCachedGeometry()
        }

        let mouse = NSEvent.mouseLocation
        let panelFrame = panel.frame

        if appState.isNotchExpanded {
            if shouldKeepOpen(mouse: mouse, panelFrame: panelFrame) {
                collapseTask?.cancel()
                collapseTask = nil
            } else if collapseTask == nil {
                scheduleCollapse()
            }
            return
        }

        pinExpandedInteraction = false
        if cachedHoverZone.contains(mouse) {
            scheduleHoverExpand(in: cachedHoverZone)
        } else {
            hoverExpandTask?.cancel()
            hoverExpandTask = nil
            canExpand = true
            lastHoverExit = Date()
        }
    }

    private func scheduleHoverExpand(in hoverZone: NSRect) {
        guard canExpand, hoverExpandTask == nil else { return }

        let recentlyLeft = Date().timeIntervalSince(lastHoverExit) < NotchAnimation.hoverReenterWindow
        if recentlyLeft {
            expand()
            return
        }

        hoverExpandTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(NotchAnimation.hoverExpandDelay))
            guard !Task.isCancelled else { return }
            self.hoverExpandTask = nil
            let mouse = NSEvent.mouseLocation
            guard hoverZone.contains(mouse), self.canExpand, !self.appState.isNotchExpanded else { return }
            self.expand()
        }
    }

    // MARK: - Expand / collapse

    private func expand() {
        guard appState.presentationMode == .notch else { return }
        hoverExpandTask?.cancel()
        hoverExpandTask = nil
        collapseTask?.cancel()
        collapseTask = nil
        guard let panel else { return }

        suppressCollapseUntil = Date().addingTimeInterval(NotchAnimation.expandDuration + 0.02)
        appState.isNotchExpanded = true
        setPanelAcceptsClicks(true, panel: panel)
        animate(toExpanded: true, panel: panel)
    }

    private func scheduleCollapse() {
        guard collapseTask == nil else { return }
        collapseTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(NotchAnimation.collapseDelay))
            guard !Task.isCancelled else { return }
            guard let panel = self.panel else { return }
            let mouse = NSEvent.mouseLocation
            guard !self.shouldKeepOpen(mouse: mouse, panelFrame: panel.frame) else {
                self.collapseTask = nil
                return
            }
            self.collapseTask = nil
            self.collapse()
        }
    }

    private func collapse() {
        guard !appState.pinExpanded else { return }
        guard let panel, let geometry = NotchGeometry.primary() else { return }

        let mouse = NSEvent.mouseLocation
        guard !shouldKeepOpen(mouse: mouse, panelFrame: panel.frame) else { return }

        collapseTask = nil
        pinExpandedInteraction = false
        appState.isNotchExpanded = false
        setPanelAcceptsClicks(false, panel: panel)
        if !appState.pinExpanded {
            panel.resignKey()
        }
        animate(toExpanded: false, panel: panel, collapsedFrame: resolvedCollapsedFrame(for: geometry))
    }

    /// nonactivatingPanel äter första klicket — av när expanded så knappar fungerar direkt.
    private func setPanelAcceptsClicks(_ expanded: Bool, panel: NotchPanel) {
        if expanded {
            panel.styleMask.remove(.nonactivatingPanel)
        } else {
            panel.styleMask.insert(.nonactivatingPanel)
        }
    }

    private func resizeForCurrentState(animated: Bool, panel: NotchPanel? = nil) {
        guard let panel = panel ?? self.panel,
              let geometry = NotchGeometry.primary() else { return }

        if appState.isNotchExpanded {
            lockExpandedInteraction()
        }

        if animated {
            animate(toExpanded: appState.isNotchExpanded, panel: panel, collapsedFrame: resolvedCollapsedFrame(for: geometry))
        } else {
            let frame = appState.isNotchExpanded
                ? geometry.expandedFrame(width: appState.expandedSize.width, height: appState.expandedSize.height)
                : resolvedCollapsedFrame(for: geometry)
            panel.setFrame(frame, display: true)
        }
    }

    private func animate(toExpanded: Bool, panel: NotchPanel, collapsedFrame: NSRect? = nil) {
        guard let geometry = NotchGeometry.primary() else { return }

        let targetFrame: NSRect
        if toExpanded {
            let size = appState.expandedSize
            targetFrame = geometry.expandedFrame(width: size.width, height: size.height)
        } else {
            targetFrame = collapsedFrame ?? resolvedCollapsedFrame(for: geometry)
        }

        let duration = toExpanded ? NotchAnimation.expandDuration : NotchAnimation.collapseDuration
        let timing = toExpanded ? NotchAnimation.expandTiming : NotchAnimation.collapseTiming

        isAnimatingResize = true
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            context.timingFunction = timing
            context.allowsImplicitAnimation = false
            panel.animator().setFrame(targetFrame, display: true)
        } completionHandler: {
            Task { @MainActor in
                self.isAnimatingResize = false
                self.canExpand = true
                if self.appState.isNotchExpanded && self.pinExpandedInteraction {
                    self.suppressCollapseUntil = Date().addingTimeInterval(0.12)
                }
            }
        }
    }
}
