import AppKit
import SwiftUI

public struct IslandMetrics: Equatable {
    public enum TopProfile: Equatable, Sendable {
        case notch
        case topBar
    }

    public var panelSize: CGSize
    public var openedWidth: CGFloat
    public var openedHeight: CGFloat
    public var closedWidth: CGFloat
    public var closedHeight: CGFloat
    public var topProfile: TopProfile

    public init(
        panelSize: CGSize,
        openedWidth: CGFloat,
        openedHeight: CGFloat,
        closedWidth: CGFloat,
        closedHeight: CGFloat,
        topProfile: TopProfile
    ) {
        self.panelSize = panelSize
        self.openedWidth = openedWidth
        self.openedHeight = openedHeight
        self.closedWidth = closedWidth
        self.closedHeight = closedHeight
        self.topProfile = topProfile
    }

    public static let fallback = IslandMetrics(
        panelSize: CGSize(width: 576, height: 260),
        openedWidth: 540,
        openedHeight: 238,
        closedWidth: 278,
        closedHeight: 38,
        topProfile: .notch
    )
}

public struct IslandView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.legibilityWeight) private var legibilityWeight

    @State private var isHovered = false
    @State private var openedByHover = false
    @State private var hoverOpenTask: Task<Void, Never>?

    private let store: PomodoroStore
    private let metrics: IslandMetrics
    private let openSettings: () -> Void

    public init(
        store: PomodoroStore,
        metrics: IslandMetrics = .fallback,
        openSettings: @escaping () -> Void = {}
    ) {
        self.store = store
        self.metrics = metrics
        self.openSettings = openSettings
    }

    public var body: some View {
        ZStack(alignment: .top) {
            Color.clear

            ZStack(alignment: .top) {
                openedSurface
                    .opacity(store.isExpanded ? 1 : 0)
                    .allowsHitTesting(store.isExpanded)

                closedSurface
                    .opacity(store.isExpanded ? 0 : 1)
                    .allowsHitTesting(!store.isExpanded)
            }
            .scaleEffect(store.isExpanded ? 1 : (isHovered ? IslandChromeMetrics.closedHoverScale : 1), anchor: .top)
            .padding(.horizontal, IslandChromeMetrics.openedShadowHorizontalInset)
            .padding(.bottom, IslandChromeMetrics.openedShadowBottomInset)
            .animation(transitionAnimation, value: store.isExpanded)
            .animation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.8), value: isHovered)
        }
        .frame(width: metrics.panelSize.width, height: metrics.panelSize.height, alignment: .top)
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
        .contextMenu { contextActions }
        .onDisappear {
            hoverOpenTask?.cancel()
            hoverOpenTask = nil
        }
    }

    private var transitionAnimation: Animation? {
        guard !reduceMotion else {
            return nil
        }
        return store.isExpanded
            ? .spring(response: 0.42, dampingFraction: 0.8, blendDuration: 0)
            : .smooth(duration: 0.3)
    }

    private var isNotchProfile: Bool {
        metrics.topProfile == .notch
    }

    private var openedHorizontalPadding: CGFloat {
        isNotchProfile ? 46 : 18
    }

    private var sessionListSideInset: CGFloat {
        isNotchProfile ? 46 : 16
    }

    private var closedMode: UnifiedBars.Mode {
        store.isRunning ? .running : .idle
    }

    private var phaseTint: Color {
        switch store.engine.phase {
        case .focus:
            IslandDesignPalette.Status.running
        case .shortBreak:
            IslandDesignPalette.Status.completed
        case .longBreak:
            IslandDesignPalette.Status.waitingForAnswer
        }
    }

    private var rightSlotText: String? {
        switch store.rightSlotPreference {
        case .count:
            "×\(surfacedTimerCount)"
        case .none:
            nil
        }
    }

    private var closedLeftSlot: V6ClosedPill.LeftSlot {
        switch store.leftSlotPreference {
        case .current:
            .bars(closedMode)
        case .activeTimer:
            .text(store.remainingText)
        }
    }

    private var surfacedTimerCount: Int {
        1
    }

    private var openedSurface: some View {
        let shape = OpenedIslandSurfaceShape(topProfile: metrics.topProfile)

        return ZStack(alignment: .top) {
            shape
                .fill(reduceTransparency ? Color.black : V6Palette.ink)
                .frame(width: metrics.openedWidth, height: metrics.openedHeight)

            VStack(spacing: 0) {
                openedHeader
                    .frame(height: metrics.closedHeight)

                openedContent
                    .frame(width: metrics.openedWidth, alignment: .top)
                    .frame(maxHeight: max(0, metrics.openedHeight - metrics.closedHeight), alignment: .top)
                    .clipped()
            }
            .frame(width: metrics.openedWidth, height: metrics.openedHeight, alignment: .top)
            .clipShape(shape)
        }
        .frame(width: metrics.openedWidth, height: metrics.openedHeight, alignment: .top)
        .onHover { hovering in
            handleOpenedHover(hovering)
        }
    }

    private var closedSurface: some View {
        Button {
            openFromClick()
        } label: {
            V6ClosedPill(
                leftSlot: closedLeftSlot,
                label: isNotchProfile ? nil : closedLabel,
                rightSlot: rightSlotText,
                layout: isNotchProfile ? .macbook : .external,
                height: metrics.closedHeight,
                physicalNotchWidth: max(0, metrics.closedWidth - 88),
                minWidth: 70
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            handleClosedHover(hovering)
        }
        .focusable()
        .onKeyPress(.return) {
            openFromClick()
            return .handled
        }
        .accessibilityLabel("Open Pomodrop")
        .help("Open Pomodrop")
    }

    private var closedLabel: String? {
        switch store.centerLabelPreference {
        case .focus:
            store.cycleText
        case .phase:
            store.phaseTitle
        case .off:
            nil
        }
    }

    private var openedHeader: some View {
        HStack(spacing: 12) {
            if !isNotchProfile {
                usageChip(title: "Pomodrop", label: store.phaseTitle, value: store.remainingText)
            } else {
                Spacer(minLength: 0)
            }

            Spacer(minLength: 0)

            HStack(spacing: 8) {
                headerIconButton(
                    systemName: store.soundsEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill",
                    tint: store.soundsEnabled ? .white.opacity(0.62) : IslandDesignPalette.Status.waitingAggregate.opacity(0.92),
                    accessibilityLabel: store.soundsEnabled ? "Mute transition sounds" : "Unmute transition sounds"
                ) {
                    store.soundsEnabled.toggle()
                }

                headerIconButton(systemName: "gearshape.fill", tint: .white.opacity(0.62), accessibilityLabel: "Open settings") {
                    openSettings()
                }

                headerIconButton(systemName: "power", tint: .white.opacity(0.62), accessibilityLabel: "Quit Pomodrop") {
                    NSApplication.shared.terminate(nil)
                }
            }
        }
        .padding(.leading, openedHorizontalPadding)
        .padding(.trailing, openedHorizontalPadding)
        .padding(.top, 2)
    }

    private var openedContent: some View {
        VStack(spacing: 8) {
            sessionPanelHeader
            timerRow
            sessionPanelFooter
        }
    }

    private var sessionPanelHeader: some View {
        HStack(spacing: 8) {
            Text("SESSIONS")
                .font(textFont(.caption2, weight: .semibold))
                .tracking(1.4)
                .foregroundStyle(V6Palette.paper.opacity(0.55))

            sessionOverviewMetric(title: "\(surfacedTimerCount) total", tint: nil)
            sessionOverviewMetric(title: "\(surfacedTimerCount) focus", tint: store.isRunning ? phaseTint : IslandDesignPalette.Status.idle)

            Spacer(minLength: 0)
        }
        .padding(.leading, sessionListSideInset)
        .padding(.trailing, sessionListSideInset)
        .frame(height: 36)
    }

    private var timerRow: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 10) {
                stateIndicator
                    .frame(width: 20, alignment: .top)

                VStack(alignment: .leading, spacing: 3) {
                    Text(rowHeadline)
                        .font(textFont(.subheadline, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    Text(rowPrompt)
                        .font(textFont(.caption, weight: .medium))
                        .foregroundStyle(V6Palette.paper.opacity(0.52))
                        .lineLimit(1)
                }

                Spacer(minLength: 10)

                HStack(spacing: 6) {
                    Text(store.remainingText)
                        .font(textFont(.caption2, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(V6Palette.paper.opacity(0.45))
                        .frame(minWidth: 42, alignment: .trailing)

                    Button {
                        openedByHover = false
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                            store.isExpanded = false
                        }
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white.opacity(0.68))
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(.white.opacity(0.045)))
                            .rotationEffect(.degrees(180))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Collapse details")
                }
            }
            .padding(.leading, sessionListSideInset)
            .padding(.trailing, sessionListSideInset)
            .padding(.top, 11)
            .padding(.bottom, 8)

            timerActionBody
                .padding(.leading, sessionListSideInset + 30)
                .padding(.trailing, sessionListSideInset)
                .padding(.bottom, 13)
        }
        .background(Color.clear)
        .contentShape(Rectangle())
    }

    private var timerActionBody: some View {
        HStack(alignment: .center, spacing: 8) {
            HStack(spacing: 8) {
                Button(store.isRunning ? "Pause" : "Start") {
                    store.toggleRunning()
                }
                .buttonStyle(IslandActionButtonStyle(kind: .primary))
                .keyboardShortcut(.defaultAction)

                Button("Reset") {
                    store.reset()
                }
                .buttonStyle(IslandActionButtonStyle(kind: .secondary))
                .keyboardShortcut("r", modifiers: .command)

                Button("Skip") {
                    store.skip()
                }
                .buttonStyle(IslandActionButtonStyle(kind: .secondary))
                .keyboardShortcut("s", modifiers: .command)
            }

            Spacer(minLength: 8)

            HStack(spacing: 8) {
                progressTrack

                Text("\(Int((store.progress * 100).rounded()))%")
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(progressColor)
                    .frame(width: 38, alignment: .trailing)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(width: 180)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.white.opacity(0.045))
            )
        }
    }

    private var progressTrack: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(V6Palette.paper.opacity(0.10))
                Capsule()
                    .fill(phaseTint.opacity(0.92))
                    .frame(width: max(6, proxy.size.width * store.progress))
            }
        }
        .frame(height: 6)
    }

    @ViewBuilder
    private var stateIndicator: some View {
        switch store.stateIndicatorPreference {
        case .animatedDot:
            animatedStatusDot
        case .bar:
            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                .fill(phaseTint)
                .frame(width: 4, height: store.isRunning ? 34 : 28)
                .frame(width: 10, height: 24, alignment: .top)
        case .glyph:
            Image(systemName: store.isRunning ? "circle.dashed" : "checkmark.circle.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(phaseTint)
                .frame(width: 10, height: 24, alignment: .top)
                .padding(.top, 4)
        case .tint:
            Circle()
                .fill(phaseTint)
                .frame(width: 8, height: 8)
                .frame(width: 10, height: 24, alignment: .top)
                .padding(.top, 7)
        }
    }

    private var sessionPanelFooter: some View {
        Color.clear
            .frame(height: 10)
    }

    private var rowHeadline: String {
        store.sessionTitle
    }

    private var rowPrompt: String {
        store.sessionPrompt
    }

    private var progressColor: Color {
        switch store.progress {
        case 0.9...:
            .red.opacity(0.95)
        case 0.7..<0.9:
            .orange.opacity(0.95)
        default:
            .green.opacity(0.95)
        }
    }

    private var animatedStatusDot: some View {
        TimelineView(.animation) { context in
            let pulse = store.isRunning
                ? (sin(context.date.timeIntervalSinceReferenceDate * 3.2) + 1) / 2
                : 0

            Circle()
                .fill(phaseTint)
                .frame(width: 9, height: 9)
                .scaleEffect(1 + (pulse * 0.18))
                .shadow(color: phaseTint.opacity(store.isRunning ? 0.36 + (pulse * 0.26) : 0), radius: 4 + (pulse * 3))
                .padding(.top, 6)
        }
        .frame(width: 10, height: 24, alignment: .top)
    }

    private func sessionOverviewMetric(title: String, tint: Color?) -> some View {
        HStack(spacing: 4) {
            if let tint {
                Circle()
                    .fill(tint)
                    .frame(width: 5.5, height: 5.5)
            }

            Text(title)
                .font(textFont(.caption2, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(tint == nil ? V6Palette.paper.opacity(0.34) : V6Palette.paper.opacity(0.48))
        }
    }

    private func usageChip(title: String, label: String, value: String) -> some View {
        HStack(spacing: 5) {
            Text(title)
                .font(textFont(.caption, weight: .semibold))
                .foregroundStyle(.white.opacity(0.74))

            Text(label)
                .font(textFont(.caption2, weight: .semibold))
                .foregroundStyle(.white.opacity(0.42))

            Text(value)
                .font(.caption.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(progressColor)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.white.opacity(0.055), in: Capsule())
    }

    private func headerIconButton(
        systemName: String,
        tint: Color,
        accessibilityLabel: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 22, height: 22)
                .background(.white.opacity(0.08), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }

    @ViewBuilder
    private var contextActions: some View {
        Button(store.isRunning ? "Pause" : "Start") {
            store.toggleRunning()
        }

        Button("Reset") {
            store.reset()
        }

        Button("Skip") {
            store.skip()
        }

        Divider()

        Button("Settings") {
            openSettings()
        }

        Divider()

        Button("Quit Pomodrop") {
            NSApplication.shared.terminate(nil)
        }
    }

    private func textWeight(_ defaultWeight: Font.Weight) -> Font.Weight {
        legibilityWeight == .bold ? .bold : defaultWeight
    }

    private func textFont(_ style: Font, weight: Font.Weight = .regular) -> Font {
        style.weight(textWeight(weight))
    }

    private func openFromClick() {
        hoverOpenTask?.cancel()
        hoverOpenTask = nil
        openedByHover = false
        withAnimation(transitionAnimation) {
            store.isExpanded = true
        }
    }

    private func handleClosedHover(_ hovering: Bool) {
        isHovered = hovering
        hoverOpenTask?.cancel()
        hoverOpenTask = nil

        guard hovering, store.hoverToOpen, !store.isExpanded else {
            return
        }

        hoverOpenTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 150_000_000)
            guard !Task.isCancelled, isHovered, !store.isExpanded else {
                return
            }

            openedByHover = true
            withAnimation(transitionAnimation) {
                store.isExpanded = true
            }
        }
    }

    private func handleOpenedHover(_ hovering: Bool) {
        isHovered = hovering

        guard !hovering, store.autoCollapseOnMouseLeave, openedByHover, store.isExpanded else {
            return
        }

        openedByHover = false
        withAnimation(transitionAnimation) {
            store.isExpanded = false
        }
    }
}

private enum IslandChromeMetrics {
    static let openedShadowHorizontalInset: CGFloat = 18
    static let openedShadowBottomInset: CGFloat = 22
    static let closedHoverScale: CGFloat = 1.028
}

private enum V6Palette {
    static let ink = Color(red: 0x0d / 255.0, green: 0x0d / 255.0, blue: 0x0f / 255.0)
    static let paper = Color(red: 0xf1 / 255.0, green: 0xea / 255.0, blue: 0xd9 / 255.0)
}

private enum IslandDesignPalette {
    enum Status {
        static let waitingAggregate = Color(red: 231.0 / 255.0, green: 167.0 / 255.0, blue: 98.0 / 255.0)
        static let waitingForApproval = Color(red: 244.0 / 255.0, green: 164.0 / 255.0, blue: 164.0 / 255.0)
        static let waitingForAnswer = Color(red: 255.0 / 255.0, green: 213.0 / 255.0, blue: 138.0 / 255.0)
        static let running = Color(red: 110.0 / 255.0, green: 167.0 / 255.0, blue: 255.0 / 255.0)
        static let completed = Color(red: 111.0 / 255.0, green: 185.0 / 255.0, blue: 130.0 / 255.0)
        static let idle = V6Palette.paper.opacity(0.35)
    }
}

struct V6ClosedPillShape: Shape {
    var cornerRadius: CGFloat?

    func path(in rect: CGRect) -> Path {
        let radius = min(cornerRadius ?? rect.height / 2, rect.width / 2, rect.height)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
        path.addArc(
            center: CGPoint(x: rect.maxX - radius, y: rect.maxY - radius),
            radius: radius,
            startAngle: .degrees(0),
            endAngle: .degrees(90),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: rect.minX + radius, y: rect.maxY))
        path.addArc(
            center: CGPoint(x: rect.minX + radius, y: rect.maxY - radius),
            radius: radius,
            startAngle: .degrees(90),
            endAngle: .degrees(180),
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

private struct NotchShape: Shape {
    var topCornerRadius: CGFloat
    var bottomCornerRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topCornerRadius, bottomCornerRadius) }
        set {
            topCornerRadius = newValue.first
            bottomCornerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let topRadius = min(topCornerRadius, rect.width / 4, rect.height / 4)
        let bottomRadius = min(bottomCornerRadius, rect.width / 4, rect.height / 2)

        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + topRadius, y: rect.minY + topRadius),
            control: CGPoint(x: rect.minX + topRadius, y: rect.minY)
        )
        path.addLine(to: CGPoint(x: rect.minX + topRadius, y: rect.maxY - bottomRadius))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + topRadius + bottomRadius, y: rect.maxY),
            control: CGPoint(x: rect.minX + topRadius, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - topRadius - bottomRadius, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - topRadius, y: rect.maxY - bottomRadius),
            control: CGPoint(x: rect.maxX - topRadius, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - topRadius, y: rect.minY + topRadius))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control: CGPoint(x: rect.maxX - topRadius, y: rect.minY)
        )
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

private struct OpenedIslandSurfaceShape: Shape {
    var topProfile: IslandMetrics.TopProfile
    var bottomCornerRadius: CGFloat = 22

    var animatableData: CGFloat {
        get { bottomCornerRadius }
        set { bottomCornerRadius = newValue }
    }

    func path(in rect: CGRect) -> Path {
        switch topProfile {
        case .notch:
            return NotchShape(topCornerRadius: 22, bottomCornerRadius: bottomCornerRadius)
                .path(in: rect)
        case .topBar:
            return V6ClosedPillShape(cornerRadius: bottomCornerRadius)
                .path(in: rect)
        }
    }
}

struct V6ClosedPill: View {
    enum Layout: Equatable {
        case external
        case macbook
    }

    enum LeftSlot: Equatable {
        case bars(UnifiedBars.Mode)
        case text(String)
    }

    var leftSlot: LeftSlot
    var label: String?
    var rightSlot: String?
    var layout: Layout
    var height: CGFloat = 32
    var physicalNotchWidth: CGFloat = 0
    var minWidth: CGFloat = 70

    @Environment(\.legibilityWeight) private var legibilityWeight

    private var pad: CGFloat {
        height / 2
    }

    var body: some View {
        switch layout {
        case .external:
            externalBody
        case .macbook:
            macbookBody
        }
    }

    private var externalBody: some View {
        let leftWidth = leftSlotWidth
        let labelWidth = label.map { CGFloat(Double($0.count) * 7.3 + 10) } ?? 0
        let rightWidth = rightSlot.map { CGFloat(14.4 + max(0.0, Double($0.count - 1)) * 7.2) } ?? 0
        let labelBlock = label == nil ? 0 : 6 + labelWidth
        let rightBlock = rightSlot == nil ? 0 : 6 + rightWidth
        let width = max(minWidth, pad * 2 + leftWidth + labelBlock + rightBlock)

        return ZStack {
            V6ClosedPillShape()
                .fill(V6Palette.ink)

            HStack(spacing: 0) {
                leftSlotView
                    .frame(width: leftWidth, height: 24)

                if let label {
                    Text(label)
                        .font(textFont(.caption2, weight: .medium))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .foregroundStyle(V6Palette.paper)
                        .padding(.leading, 6)
                }

                Spacer(minLength: 6)

                if let rightSlot {
                    rightSlotView(rightSlot)
                }
            }
            .padding(.horizontal, pad)
        }
        .frame(width: width, height: height)
        .animation(.timingCurve(0.4, 0, 0.2, 1, duration: 0.45), value: label)
        .animation(.timingCurve(0.4, 0, 0.2, 1, duration: 0.45), value: rightSlot)
        .animation(.timingCurve(0.4, 0, 0.2, 1, duration: 0.45), value: leftSlot)
    }

    private var macbookBody: some View {
        let outerWidth = 44 + physicalNotchWidth + 44

        return ZStack {
            V6ClosedPillShape()
                .fill(V6Palette.ink)

            HStack(spacing: 0) {
                leftSlotView
                    .frame(width: leftSlotWidth, height: 24)

                Spacer(minLength: 0)

                if let rightSlot {
                    rightSlotView(rightSlot)
                }
            }
            .padding(.horizontal, pad)
        }
        .frame(width: outerWidth, height: height)
    }

    private var leftSlotWidth: CGFloat {
        switch leftSlot {
        case .bars:
            24
        case .text:
            42
        }
    }

    @ViewBuilder
    private var leftSlotView: some View {
        switch leftSlot {
        case .bars(let mode):
            UnifiedBars(mode: mode, size: 24)
        case .text(let text):
            Text(text)
                .font(textFont(.caption2, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .foregroundStyle(V6Palette.paper.opacity(0.74))
        }
    }

    private func rightSlotView(_ text: String) -> some View {
        Text(text)
            .font(textFont(.caption2, weight: .semibold))
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(V6Palette.paper.opacity(0.72))
    }

    private func textFont(_ style: Font, weight: Font.Weight = .regular) -> Font {
        style.weight(legibilityWeight == .bold ? .bold : weight)
    }
}

struct UnifiedBars: View {
    enum Mode: Equatable {
        case idle
        case running
        case waiting
    }

    var mode: Mode
    var size: CGFloat = 24
    var tint: Color = V6Palette.paper

    private static let box: CGFloat = 24
    private static let barWidth: CGFloat = 2.5
    private static let center: CGFloat = 12

    private static let columns: [Column] = [
        Column(x: 5.25, idleHeight: 3, waveCycle: [4, 12, 4], waveDelay: 0.00, waitHeight: 10),
        Column(x: 10.75, idleHeight: 5, waveCycle: [6, 14, 6], waveDelay: 0.15, waitHeight: 0),
        Column(x: 16.25, idleHeight: 3, waveCycle: [4, 10, 4], waveDelay: 0.30, waitHeight: 10),
    ]

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, canvasSize in
                withScaledContext(context, canvasSize) { context in
                    drawBars(context: context, time: timeline.date.timeIntervalSinceReferenceDate)
                }
            }
        }
        .frame(width: size, height: size)
    }

    private func withScaledContext(
        _ context: GraphicsContext,
        _ canvasSize: CGSize,
        body: (GraphicsContext) -> Void
    ) {
        var context = context
        let side = min(canvasSize.width, canvasSize.height)
        let scale = side / Self.box
        let dx = (canvasSize.width - side) / 2
        let dy = (canvasSize.height - side) / 2
        context.translateBy(x: dx, y: dy)
        context.scaleBy(x: scale, y: scale)
        body(context)
    }

    private func drawBars(context: GraphicsContext, time: TimeInterval) {
        for column in Self.columns {
            let geometry = barGeometry(for: column, time: time)
            guard geometry.opacity > 0, geometry.height > 0 else {
                continue
            }

            let rect = CGRect(
                x: column.x,
                y: geometry.y,
                width: Self.barWidth,
                height: geometry.height
            )
            let path = Path(
                roundedRect: rect,
                cornerSize: CGSize(width: Self.barWidth / 2, height: Self.barWidth / 2)
            )
            context.fill(path, with: .color(tint.opacity(geometry.opacity)))
        }
    }

    private func barGeometry(for column: Column, time: TimeInterval) -> (height: CGFloat, y: CGFloat, opacity: Double) {
        switch mode {
        case .idle:
            let height = column.idleHeight
            let isMiddle = column.x == Self.columns[1].x
            let breath = isMiddle ? 0.7 + 0.3 * abs(sin(time * 2 * .pi / 2.8)) : 1.0
            return (height, Self.center - height / 2, breath)
        case .running:
            let period: TimeInterval = 0.9
            let rawPhase = (time - column.waveDelay).truncatingRemainder(dividingBy: period) / period
            let phase = rawPhase < 0 ? rawPhase + 1 : rawPhase
            let height: CGFloat
            if phase < 0.5 {
                let t = phase / 0.5
                height = column.waveCycle[0] + (column.waveCycle[1] - column.waveCycle[0]) * t
            } else {
                let t = (phase - 0.5) / 0.5
                height = column.waveCycle[1] + (column.waveCycle[2] - column.waveCycle[1]) * t
            }
            return (height, Self.center - height / 2, 1.0)
        case .waiting:
            let height = column.waitHeight
            guard height > 0 else {
                return (0, Self.center, 0)
            }
            let isLeading = column.x < Self.center
            let period: TimeInterval = 1.8
            let offset = isLeading ? 0.0 : period / 2
            let progress = ((time + offset).truncatingRemainder(dividingBy: period)) / period
            let wave = 0.5 - 0.5 * cos(progress * 2 * .pi)
            let opacity = 0.55 + 0.45 * wave
            return (height, Self.center - height / 2, opacity)
        }
    }

    private struct Column: Equatable {
        let x: CGFloat
        let idleHeight: CGFloat
        let waveCycle: [CGFloat]
        let waveDelay: TimeInterval
        let waitHeight: CGFloat
    }
}

private struct IslandActionButtonStyle: ButtonStyle {
    enum Kind {
        case primary
        case secondary
        case warning
    }

    let kind: Kind
    var expands = false

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.legibilityWeight) private var legibilityWeight

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.caption.weight(textWeight(.semibold)))
            .foregroundStyle(foregroundColor)
            .lineLimit(1)
            .frame(maxWidth: expands ? .infinity : nil)
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .background(backgroundColor(configuration.isPressed), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .opacity(configuration.isPressed ? 0.82 : 1)
    }

    private var foregroundColor: Color {
        guard isEnabled else {
            return V6Palette.paper.opacity(0.42)
        }

        switch kind {
        case .primary:
            return .black.opacity(0.88)
        case .warning:
            return .white
        case .secondary:
            return V6Palette.paper.opacity(0.78)
        }
    }

    private func backgroundColor(_ isPressed: Bool) -> Color {
        guard isEnabled else {
            return Color.white.opacity(0.055)
        }

        let pressedFactor = isPressed ? 0.78 : 1
        switch kind {
        case .primary:
            return V6Palette.paper.opacity(pressedFactor)
        case .warning:
            return Color(red: 0.85, green: 0.55, blue: 0.15).opacity(pressedFactor)
        case .secondary:
            return Color.white.opacity(isPressed ? 0.11 : 0.065)
        }
    }

    private func textWeight(_ defaultWeight: Font.Weight) -> Font.Weight {
        legibilityWeight == .bold ? .bold : defaultWeight
    }
}
