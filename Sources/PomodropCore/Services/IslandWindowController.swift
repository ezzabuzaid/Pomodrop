import AppKit
import SwiftUI

@MainActor
public final class IslandWindowController: NSObject {
    private static let notchedOpenedWidth: CGFloat = 540
    private static let topBarOpenedWidth: CGFloat = 520
    private static let openedSurfaceMinHeight: CGFloat = 190
    private static let openedSurfaceContentHeight: CGFloat = 162
    private static let openedShadowHorizontalInset: CGFloat = 18
    private static let openedShadowBottomInset: CGFloat = 22
    private static let externalDisplayNotchWidth: CGFloat = 190
    private static let externalDisplayNotchHeight: CGFloat = 38

    private let store: PomodoroStore
    private let openSettings: () -> Void
    private var panel: IslandPanel?
    private var hostingView: IslandHostingView?
    private var metrics: IslandMetrics = .fallback

    public init(store: PomodoroStore, openSettings: @escaping () -> Void = {}) {
        self.store = store
        self.openSettings = openSettings
        super.init()
        self.store.appearanceDidChange = { [weak self] in
            self?.refreshMetricsAndRootView()
            self?.positionPanel(animated: false)
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    public func show() {
        if let panel {
            panel.orderFrontRegardless()
            refreshMetricsAndRootView()
            positionPanel(animated: false)
            return
        }

        metrics = makeMetrics(for: preferredScreen())

        let hostingView = IslandHostingView(rootView: IslandView(store: store, metrics: metrics, openSettings: openSettings))
        hostingView.frame = NSRect(origin: .zero, size: metrics.panelSize)
        hostingView.autoresizingMask = [.width, .height]
        hostingView.visibleRectProvider = { [weak self] bounds in
            self?.visibleContentRect(in: bounds)
        }

        let panel = IslandPanel(
            contentRect: targetFrame(for: metrics.panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        panel.contentView = hostingView
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        panel.isMovable = false
        panel.isMovableByWindowBackground = false
        panel.isReleasedWhenClosed = false
        panel.worksWhenModal = true
        panel.animationBehavior = .none
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.acceptsMouseMovedEvents = true
        panel.title = "Pomodrop"

        self.panel = panel
        self.hostingView = hostingView

        registerForScreenChanges()
        panel.orderFrontRegardless()
        positionPanel(animated: false)
    }

    private func registerForScreenChanges() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(displayConfigurationChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(displayConfigurationChanged),
            name: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil
        )
    }

    @objc
    private func displayConfigurationChanged(_ notification: Notification) {
        refreshMetricsAndRootView()
        positionPanel(animated: false)
    }

    private func refreshMetricsAndRootView() {
        metrics = makeMetrics(for: preferredScreen())
        hostingView?.rootView = IslandView(store: store, metrics: metrics, openSettings: openSettings)
        hostingView?.frame = NSRect(origin: .zero, size: metrics.panelSize)
    }

    private func positionPanel(animated: Bool) {
        guard let panel else {
            return
        }

        panel.setFrame(targetFrame(for: metrics.panelSize), display: true, animate: animated)
    }

    private func targetFrame(for size: CGSize) -> NSRect {
        let screen = preferredScreen()
        let screenFrame = screen.frame
        let visibleFrame = screen.visibleFrame

        let desiredX = screenFrame.midX - (size.width / 2)
        let minimumX = visibleFrame.minX + 8
        let maximumX = visibleFrame.maxX - size.width - 8
        let x = clamp(desiredX, minimum: minimumX, maximum: maximumX)

        let y = screenFrame.maxY - size.height

        return NSRect(
            x: round(x),
            y: round(y),
            width: size.width,
            height: size.height
        )
    }

    private func preferredScreen() -> NSScreen {
        if let notchedScreen = NSScreen.screens.first(where: screenHasNotch) {
            return notchedScreen
        }

        if let mainScreen = NSScreen.main {
            return mainScreen
        }

        return NSScreen.screens.first!
    }

    private func screenHasNotch(_ screen: NSScreen) -> Bool {
        screen.safeAreaInsets.top > 0 ||
            screen.auxiliaryTopLeftArea?.isEmpty == false ||
            screen.auxiliaryTopRightArea?.isEmpty == false
    }

    private func makeMetrics(for screen: NSScreen) -> IslandMetrics {
        let isNotched = usesNotchProfile(for: screen)
        let closedHeight = islandClosedHeight(for: screen, isNotched: isNotched)
        let notchWidth = notchWidth(for: screen, isNotched: isNotched)
        let openedWidth = isNotched ? Self.notchedOpenedWidth : Self.topBarOpenedWidth
        let openedHeight = max(Self.openedSurfaceMinHeight, closedHeight + Self.openedSurfaceContentHeight)
        let panelSize = CGSize(
            width: openedWidth + (Self.openedShadowHorizontalInset * 2),
            height: openedHeight + Self.openedShadowBottomInset
        )
        let closedWidth = isNotched ? notchWidth + 88 : 360

        return IslandMetrics(
            panelSize: panelSize,
            openedWidth: openedWidth,
            openedHeight: openedHeight,
            closedWidth: closedWidth,
            closedHeight: closedHeight,
            topProfile: isNotched ? .notch : .topBar
        )
    }

    private func usesNotchProfile(for screen: NSScreen) -> Bool {
        switch store.displayProfilePreference {
        case .automatic:
            return screenHasNotch(screen)
        case .notch:
            return true
        case .topBar:
            return false
        }
    }

    private func notchWidth(for screen: NSScreen, isNotched: Bool) -> CGFloat {
        guard isNotched else {
            return Self.externalDisplayNotchWidth
        }

        let leftPadding = screen.auxiliaryTopLeftArea?.width ?? 0
        let rightPadding = screen.auxiliaryTopRightArea?.width ?? 0
        let width = screen.frame.width - leftPadding - rightPadding + 4
        return width > 0 ? width : Self.externalDisplayNotchWidth
    }

    private func islandClosedHeight(for screen: NSScreen, isNotched: Bool) -> CGFloat {
        if isNotched, screen.safeAreaInsets.top > 0 {
            return screen.safeAreaInsets.top
        }

        let reservedTopInset = max(0, screen.frame.maxY - screen.visibleFrame.maxY)
        if reservedTopInset > 0 {
            return reservedTopInset
        }

        return isNotched ? Self.externalDisplayNotchHeight : 24
    }

    private func visibleContentRect(in bounds: NSRect) -> NSRect {
        let surfaceMinY = bounds.maxY - metrics.openedHeight

        if store.isExpanded {
            return NSRect(
                x: Self.openedShadowHorizontalInset,
                y: surfaceMinY,
                width: metrics.openedWidth,
                height: metrics.openedHeight
            )
        }

        let closedWidth = min(metrics.closedWidth, metrics.openedWidth)
        return NSRect(
            x: Self.openedShadowHorizontalInset + ((metrics.openedWidth - closedWidth) / 2),
            y: bounds.maxY - metrics.closedHeight,
            width: closedWidth,
            height: metrics.closedHeight
        )
    }

    private func clamp(_ value: CGFloat, minimum: CGFloat, maximum: CGFloat) -> CGFloat {
        guard minimum <= maximum else {
            return value
        }

        return min(max(value, minimum), maximum)
    }
}

private final class IslandHostingView: NSHostingView<IslandView> {
    var visibleRectProvider: ((NSRect) -> NSRect?)?

    override var isOpaque: Bool {
        false
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeKey()
        super.mouseDown(with: event)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let visibleRect = visibleRectProvider?(bounds),
              visibleRect.contains(point) else {
            return nil
        }

        return super.hitTest(point) ?? self
    }

    required init(rootView: IslandView) {
        super.init(rootView: rootView)
        configureTransparency()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        configureTransparency()
    }

    private func configureTransparency() {
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
    }
}
