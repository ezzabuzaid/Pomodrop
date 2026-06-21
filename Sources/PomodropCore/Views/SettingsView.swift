import SwiftUI

public struct SettingsView: View {
    private enum Page: String, CaseIterable, Identifiable {
        case appearance
        case timer
        case behavior
        case about

        var id: String { rawValue }

        var title: String {
            switch self {
            case .appearance: "Appearance"
            case .timer: "Timer"
            case .behavior: "Behavior"
            case .about: "About"
            }
        }

        var symbol: String {
            switch self {
            case .appearance: "circle.hexagongrid.fill"
            case .timer: "timer"
            case .behavior: "point.topleft.down.curvedto.point.bottomright.up"
            case .about: "info.circle.fill"
            }
        }
    }

    private let store: PomodoroStore
    @State private var page: Page = .appearance
    @State private var previewMode: UnifiedBars.Mode = .idle
    @State private var previewTimerSnapshot: AppearanceTimerPreviewSnapshot = .focus
    @Environment(\.legibilityWeight) private var legibilityWeight

    public init(store: PomodoroStore) {
        self.store = store
    }

    public var body: some View {
        HStack(spacing: 0) {
            sidebar

            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    switch page {
                    case .appearance:
                        appearancePage
                    case .timer:
                        timerPage
                    case .behavior:
                        behaviorPage
                    case .about:
                        aboutPage
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .background(SettingsPalette.ink)
        }
        .frame(minWidth: 760, idealWidth: 820, minHeight: 620, idealHeight: 680)
        .background(SettingsPalette.ink)
        .preferredColorScheme(.dark)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("POMODROP")
                .font(textFont(.caption2, weight: .semibold))
                .tracking(1.4)
                .foregroundStyle(SettingsPalette.paper.opacity(0.48))
                .padding(.horizontal, 14)
                .padding(.top, 22)
                .padding(.bottom, 8)

            ForEach(Page.allCases) { item in
                Button {
                    page = item
                } label: {
                    HStack(spacing: 9) {
                        Image(systemName: item.symbol)
                            .font(.caption.weight(.semibold))
                            .frame(width: 16)

                        Text(item.title)
                            .font(textFont(.callout, weight: .semibold))

                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(page == item ? SettingsPalette.paper.opacity(0.94) : SettingsPalette.paper.opacity(0.48))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(page == item ? Color.white.opacity(0.075) : Color.clear)
                    )
                }
                .buttonStyle(.plain)
                .focusable(false)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .frame(width: 170)
        .background(Color.black.opacity(0.22))
    }

    private var appearancePage: some View {
        VStack(alignment: .leading, spacing: 28) {
            partHeader("Appearance")

            VStack(alignment: .leading, spacing: 12) {
                sectionHeader("Display profile", note: "Choose the island geometry to preview and apply.")

                HStack(spacing: 12) {
                    displayProfileCard(
                        .automatic,
                        icon: "sparkles",
                        title: "Automatic",
                        note: "Use the current screen"
                    )
                    displayProfileCard(
                        .topBar,
                        icon: "display",
                        title: "Top Bar",
                        note: "External display shape"
                    )
                    displayProfileCard(
                        .notch,
                        icon: "laptopcomputer",
                        title: "MacBook Notch",
                        note: "Hardware notch shape"
                    )
                }
            }

            settingsPart("Slots") {
                optionRow("Left slot") {
                    preferenceChip("Current", selected: store.leftSlotPreference == .current) {
                        store.leftSlotPreference = .current
                    }
                    preferenceChip("Active timer", selected: store.leftSlotPreference == .activeTimer) {
                        store.leftSlotPreference = .activeTimer
                    }
                }

                optionRow("Right slot") {
                    preferenceChip("Count", selected: store.rightSlotPreference == .count) {
                        store.rightSlotPreference = .count
                    }
                    preferenceChip("None", selected: store.rightSlotPreference == .none) {
                        store.rightSlotPreference = .none
                    }
                }

                optionRow("Center label") {
                    preferenceChip("Session", selected: store.centerLabelPreference == .focus) {
                        store.centerLabelPreference = .focus
                    }
                    preferenceChip("Phase", selected: store.centerLabelPreference == .phase) {
                        store.centerLabelPreference = .phase
                    }
                    preferenceChip("Off", selected: store.centerLabelPreference == .off) {
                        store.centerLabelPreference = .off
                    }
                }
            }

            previewSection

            settingsPart("Session indicator") {
                optionRow("Style") {
                    preferenceChip("Animated dot", selected: store.stateIndicatorPreference == .animatedDot) {
                        store.stateIndicatorPreference = .animatedDot
                    }
                    preferenceChip("Bar", selected: store.stateIndicatorPreference == .bar) {
                        store.stateIndicatorPreference = .bar
                    }
                    preferenceChip("Glyph", selected: store.stateIndicatorPreference == .glyph) {
                        store.stateIndicatorPreference = .glyph
                    }
                    preferenceChip("Tint", selected: store.stateIndicatorPreference == .tint) {
                        store.stateIndicatorPreference = .tint
                    }
                }
            }
        }
    }

    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Preview", note: appearancePolicy.previewNote)

            SettingsPreviewStage {
                VStack(spacing: 18) {
                    V6ClosedPill(
                        leftSlot: previewLeftSlot,
                        label: previewUsesNotch ? nil : previewLabel,
                        rightSlot: previewRightSlot,
                        layout: previewUsesNotch ? .macbook : .external,
                        height: previewUsesNotch ? 32 : 30,
                        physicalNotchWidth: 180,
                        minWidth: 70
                    )

                    HStack(spacing: 8) {
                        previewControls
                        Spacer(minLength: 0)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 18)
            }
        }
    }

    @ViewBuilder
    private var previewControls: some View {
        switch appearancePolicy.previewControlSet {
        case .stateModes:
            preferenceChip("Idle", selected: previewMode == .idle) {
                previewMode = .idle
            }
            preferenceChip("Running", selected: previewMode == .running) {
                previewMode = .running
            }
            preferenceChip("Waiting", selected: previewMode == .waiting) {
                previewMode = .waiting
            }
        case .timerSnapshots:
            ForEach(AppearanceTimerPreviewSnapshot.allCases) { snapshot in
                preferenceChip(snapshot.title, selected: previewTimerSnapshot == snapshot) {
                    previewTimerSnapshot = snapshot
                }
            }
        }
    }

    private var timerPage: some View {
        VStack(alignment: .leading, spacing: 28) {
            partHeader("Timer")

            settingsPart("Durations") {
                numberRow("Focus", value: binding(\.focusMinutes), range: PomodoroStore.focusMinuteRange, suffix: "min")
                numberRow("Short break", value: binding(\.shortBreakMinutes), range: PomodoroStore.breakMinuteRange, suffix: "min")
                numberRow("Long break", value: binding(\.longBreakMinutes), range: PomodoroStore.longBreakMinuteRange, suffix: "min")
                numberRow("Long break after", value: binding(\.focusesBeforeLongBreak), range: PomodoroStore.focusesBeforeLongBreakRange, suffix: "focuses")
            }

            settingsPart("Flow") {
                optionRow("Next session") {
                    booleanChip("Auto-start", isOn: binding(\.autoStartNextSession))
                }
                optionRow("Sound") {
                    booleanChip("Transition sound", isOn: binding(\.soundsEnabled))
                }
                optionRow("Notifications") {
                    booleanChip("Enabled", isOn: binding(\.notificationsEnabled))
                }
            }
        }
    }

    private var behaviorPage: some View {
        VStack(alignment: .leading, spacing: 28) {
            partHeader("Behavior")

            settingsPart("Island") {
                optionRow("Open") {
                    booleanChip("Hover to open", isOn: binding(\.hoverToOpen))
                }
                optionRow("Close") {
                    booleanChip("Auto-collapse", isOn: binding(\.autoCollapseOnMouseLeave))
                }
            }

            SettingsPreviewStage {
                VStack(alignment: .leading, spacing: 10) {
                    Text("STATUS BAR PANEL")
                        .font(textFont(.caption2, weight: .semibold))
                        .tracking(1.4)
                        .foregroundStyle(SettingsPalette.paper.opacity(0.45))

                    Text("Pinned across spaces")
                        .font(textFont(.callout, weight: .semibold))
                        .foregroundStyle(SettingsPalette.paper.opacity(0.88))

                    Text("The island keeps the Open Island top-edge placement and transparent hit area.")
                        .font(textFont(.caption, weight: .medium))
                        .foregroundStyle(SettingsPalette.paper.opacity(0.42))
                        .lineLimit(2)
                }
                .padding(18)
            }
        }
    }

    private var aboutPage: some View {
        VStack(alignment: .leading, spacing: 28) {
            partHeader("About")

            SettingsPreviewStage {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        UnifiedBars(mode: .idle, size: 28)
                            .frame(width: 34, height: 34)
                            .background(Color.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                        VStack(alignment: .leading, spacing: 3) {
                            Text("Pomodrop")
                                .font(textFont(.headline, weight: .semibold))
                                .foregroundStyle(SettingsPalette.paper.opacity(0.92))

                            Text("Open Island-style focus timer")
                                .font(textFont(.caption, weight: .medium))
                                .foregroundStyle(SettingsPalette.paper.opacity(0.42))
                        }

                        Spacer(minLength: 0)
                    }

                    HStack(spacing: 8) {
                        Button("Reset timer") {
                            store.reset()
                        }
                        .buttonStyle(SettingsActionButtonStyle(kind: .secondary))

                        Button("Quit") {
                            NSApplication.shared.terminate(nil)
                        }
                        .buttonStyle(SettingsActionButtonStyle(kind: .primary))
                    }
                }
                .padding(18)
            }
        }
    }

    private var previewUsesNotch: Bool {
        store.displayProfilePreference != .topBar
    }

    private var appearancePolicy: AppearanceSettingsPolicy {
        AppearanceSettingsPolicy(leftSlotPreference: store.leftSlotPreference)
    }

    private var previewLeftSlot: V6ClosedPill.LeftSlot {
        switch store.leftSlotPreference {
        case .current:
            .bars(previewMode)
        case .activeTimer:
            .text(previewTimerText)
        }
    }

    private var previewTimerText: String {
        PomodoroTimeFormatter.string(
            from: previewTimerSnapshot.seconds(
                focusMinutes: store.focusMinutes,
                shortBreakMinutes: store.shortBreakMinutes,
                longBreakMinutes: store.longBreakMinutes
            )
        )
    }

    private var previewRightSlot: String? {
        switch store.rightSlotPreference {
        case .count:
            "×1"
        case .none:
            nil
        }
    }

    private var previewLabel: String? {
        switch store.centerLabelPreference {
        case .focus:
            store.cycleText
        case .phase:
            store.phaseTitle
        case .off:
            nil
        }
    }

    private func displayProfileCard(
        _ profile: IslandDisplayProfilePreference,
        icon: String,
        title: String,
        note: String
    ) -> some View {
        let selected = store.displayProfilePreference == profile

        return Button {
            store.displayProfilePreference = profile
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: icon)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(selected ? SettingsPalette.paper.opacity(0.95) : SettingsPalette.paper.opacity(0.52))
                        .frame(width: 34, height: 34)
                        .background(Color.white.opacity(selected ? 0.12 : 0.055), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                    Spacer(minLength: 0)

                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(SettingsPalette.paper.opacity(0.88))
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(textFont(.callout, weight: .semibold))
                        .foregroundStyle(SettingsPalette.paper.opacity(0.94))
                    Text(note)
                        .font(textFont(.caption, weight: .medium))
                        .foregroundStyle(SettingsPalette.paper.opacity(0.42))
                        .lineLimit(2)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 116, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(selected ? 0.085 : 0.032))
            )
        }
        .buttonStyle(.plain)
        .focusable(false)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(selected ? "Selected" : "Not selected"))
    }

    private func settingsPart<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(title, note: nil)
            VStack(alignment: .leading, spacing: 10) {
                content()
            }
        }
    }

    private func optionRow<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .center, spacing: 14) {
            Text(title)
                .font(textFont(.callout, weight: .semibold))
                .foregroundStyle(SettingsPalette.paper.opacity(0.72))
                .frame(width: 118, alignment: .leading)

            HStack(spacing: 8) {
                content()
            }

            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
    }

    private func numberRow(_ title: String, value: Binding<Int>, range: ClosedRange<Int>, suffix: String) -> some View {
        optionRow(title) {
            HStack(spacing: 8) {
                Text("\(value.wrappedValue)")
                    .font(.callout.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(SettingsPalette.paper.opacity(0.9))
                    .frame(minWidth: 42, alignment: .trailing)

                Text(suffix)
                    .font(textFont(.caption, weight: .medium))
                    .foregroundStyle(SettingsPalette.paper.opacity(0.42))

                Stepper("", value: value, in: range)
                    .labelsHidden()
                    .controlSize(.small)
            }
            .padding(.leading, 10)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }

    private func preferenceChip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(textFont(.caption, weight: .semibold))
                .foregroundStyle(selected ? Color.black.opacity(0.86) : SettingsPalette.paper.opacity(0.68))
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(selected ? SettingsPalette.paper.opacity(0.92) : Color.white.opacity(0.055), in: Capsule())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(selected ? "Selected" : "Not selected"))
    }

    private func booleanChip(_ title: String, isOn: Binding<Bool>) -> some View {
        Button {
            isOn.wrappedValue.toggle()
        } label: {
            HStack(spacing: 7) {
                Circle()
                    .fill(isOn.wrappedValue ? SettingsPalette.running : SettingsPalette.paper.opacity(0.32))
                    .frame(width: 6, height: 6)

                Text(title)
                    .font(textFont(.caption, weight: .semibold))
            }
            .foregroundStyle(isOn.wrappedValue ? SettingsPalette.paper.opacity(0.88) : SettingsPalette.paper.opacity(0.52))
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(Color.white.opacity(isOn.wrappedValue ? 0.075 : 0.045), in: Capsule())
        }
        .buttonStyle(.plain)
        .focusable(false)
    }

    private func partHeader(_ title: String) -> some View {
        Text(title)
            .font(textFont(.title3, weight: .semibold))
            .foregroundStyle(SettingsPalette.paper.opacity(0.96))
    }

    private func sectionHeader(_ title: String, note: String?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased())
                .font(textFont(.caption2, weight: .semibold))
                .tracking(1.4)
                .foregroundStyle(SettingsPalette.paper.opacity(0.55))

            if let note {
                Text(note)
                    .font(textFont(.caption, weight: .medium))
                    .foregroundStyle(SettingsPalette.paper.opacity(0.38))
                    .lineLimit(2)
            }
        }
    }

    private func binding<Value>(_ keyPath: ReferenceWritableKeyPath<PomodoroStore, Value>) -> Binding<Value> {
        Binding(
            get: { store[keyPath: keyPath] },
            set: { store[keyPath: keyPath] = $0 }
        )
    }

    private func textWeight(_ defaultWeight: Font.Weight) -> Font.Weight {
        legibilityWeight == .bold ? .bold : defaultWeight
    }

    private func textFont(_ style: Font, weight: Font.Weight = .regular) -> Font {
        style.weight(textWeight(weight))
    }
}

private struct SettingsPreviewStage<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ZStack {
            SettingsPreviewWallpaper()
            content
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct SettingsPreviewWallpaper: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.10, green: 0.12, blue: 0.09),
                    Color(red: 0.055, green: 0.055, blue: 0.06),
                    Color(red: 0.08, green: 0.10, blue: 0.08),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(spacing: 9) {
                ForEach(0..<8, id: \.self) { index in
                    Capsule()
                        .fill(Color.white.opacity(index.isMultiple(of: 2) ? 0.025 : 0.014))
                        .frame(height: 5)
                        .offset(x: CGFloat(index % 3) * 28)
                }
            }
            .rotationEffect(.degrees(-8))
            .opacity(0.7)
        }
    }
}

private enum SettingsPalette {
    static let ink = Color(red: 0x0d / 255.0, green: 0x0d / 255.0, blue: 0x0f / 255.0)
    static let paper = Color(red: 0xf1 / 255.0, green: 0xea / 255.0, blue: 0xd9 / 255.0)
    static let running = Color(red: 110.0 / 255.0, green: 167.0 / 255.0, blue: 255.0 / 255.0)
}

private struct SettingsActionButtonStyle: ButtonStyle {
    enum Kind {
        case primary
        case secondary
    }

    let kind: Kind

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.caption.weight(.semibold))
            .foregroundStyle(kind == .primary ? Color.black.opacity(0.86) : SettingsPalette.paper.opacity(0.72))
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .background(
                (kind == .primary ? SettingsPalette.paper.opacity(configuration.isPressed ? 0.76 : 0.92) : Color.white.opacity(configuration.isPressed ? 0.10 : 0.06)),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
    }
}
