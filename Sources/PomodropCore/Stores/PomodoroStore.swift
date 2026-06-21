import AppKit
import Foundation
import Observation

public protocol PhaseSoundPlaying {
    func playTransitionSound(for transition: PomodoroTransition)
}

public struct SystemPhaseSoundPlayer: PhaseSoundPlaying {
    public init() {}

    public func playTransitionSound(for transition: PomodoroTransition) {
        let soundName = transition.to == .focus ? "Glass" : "Ping"
        NSSound(named: NSSound.Name(soundName))?.play()
    }
}

public enum IslandDisplayProfilePreference: String, CaseIterable, Identifiable, Sendable {
    case automatic
    case topBar
    case notch

    public var id: String { rawValue }
}

public enum IslandLeftSlotPreference: String, CaseIterable, Identifiable, Sendable {
    case current
    case activeTimer

    public var id: String { rawValue }
}

public enum IslandRightSlotPreference: String, CaseIterable, Identifiable, Sendable {
    case count
    case none

    public var id: String { rawValue }
}

public enum IslandCenterLabelPreference: String, CaseIterable, Identifiable, Sendable {
    case focus
    case phase
    case off

    public var id: String { rawValue }
}

public enum IslandStateIndicatorPreference: String, CaseIterable, Identifiable, Sendable {
    case animatedDot
    case bar
    case glyph
    case tint

    public var id: String { rawValue }
}

@MainActor
@Observable
public final class PomodoroStore {
    public private(set) var engine: PomodoroEngine
    public var isExpanded = false
    public var soundsEnabled: Bool {
        didSet { persist(soundsEnabled, for: .soundsEnabled) }
    }
    public var notificationsEnabled: Bool {
        didSet { persist(notificationsEnabled, for: .notificationsEnabled) }
    }
    public var autoStartNextSession: Bool {
        didSet { persist(autoStartNextSession, for: .autoStartNextSession) }
    }
    public var hoverToOpen: Bool {
        didSet { persist(hoverToOpen, for: .hoverToOpen) }
    }
    public var autoCollapseOnMouseLeave: Bool {
        didSet { persist(autoCollapseOnMouseLeave, for: .autoCollapseOnMouseLeave) }
    }
    public var displayProfilePreference: IslandDisplayProfilePreference {
        didSet {
            persist(displayProfilePreference, for: .displayProfilePreference)
            appearanceDidChange?()
        }
    }
    public var leftSlotPreference: IslandLeftSlotPreference {
        didSet { persist(leftSlotPreference, for: .leftSlotPreference) }
    }
    public var rightSlotPreference: IslandRightSlotPreference {
        didSet { persist(rightSlotPreference, for: .rightSlotPreference) }
    }
    public var centerLabelPreference: IslandCenterLabelPreference {
        didSet { persist(centerLabelPreference, for: .centerLabelPreference) }
    }
    public var stateIndicatorPreference: IslandStateIndicatorPreference {
        didSet { persist(stateIndicatorPreference, for: .stateIndicatorPreference) }
    }
    public var focusMinutes: Int {
        didSet {
            focusMinutes = Self.clamp(focusMinutes, in: Self.focusMinuteRange)
            persist(focusMinutes, for: .focusMinutes)
            applyDurationsFromSettings()
        }
    }
    public var shortBreakMinutes: Int {
        didSet {
            shortBreakMinutes = Self.clamp(shortBreakMinutes, in: Self.breakMinuteRange)
            persist(shortBreakMinutes, for: .shortBreakMinutes)
            applyDurationsFromSettings()
        }
    }
    public var longBreakMinutes: Int {
        didSet {
            longBreakMinutes = Self.clamp(longBreakMinutes, in: Self.longBreakMinuteRange)
            persist(longBreakMinutes, for: .longBreakMinutes)
            applyDurationsFromSettings()
        }
    }
    public var focusesBeforeLongBreak: Int {
        didSet {
            focusesBeforeLongBreak = Self.clamp(focusesBeforeLongBreak, in: Self.focusesBeforeLongBreakRange)
            persist(focusesBeforeLongBreak, for: .focusesBeforeLongBreak)
            applyDurationsFromSettings()
        }
    }

    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private let soundPlayer: any PhaseSoundPlaying
    @ObservationIgnored public var appearanceDidChange: (() -> Void)?

    public static let focusMinuteRange = 1...120
    public static let breakMinuteRange = 1...60
    public static let longBreakMinuteRange = 1...120
    public static let focusesBeforeLongBreakRange = 1...12

    public init(
        engine: PomodoroEngine = PomodoroEngine(),
        soundPlayer: any PhaseSoundPlaying = SystemPhaseSoundPlayer()
    ) {
        self.soundPlayer = soundPlayer
        let defaults = UserDefaults.standard
        let focusMinutes = Self.integer(for: .focusMinutes, defaultValue: engine.durations.focus / 60, range: Self.focusMinuteRange, defaults: defaults)
        let shortBreakMinutes = Self.integer(for: .shortBreakMinutes, defaultValue: engine.durations.shortBreak / 60, range: Self.breakMinuteRange, defaults: defaults)
        let longBreakMinutes = Self.integer(for: .longBreakMinutes, defaultValue: engine.durations.longBreak / 60, range: Self.longBreakMinuteRange, defaults: defaults)
        let focusesBeforeLongBreak = Self.integer(for: .focusesBeforeLongBreak, defaultValue: engine.durations.focusesBeforeLongBreak, range: Self.focusesBeforeLongBreakRange, defaults: defaults)
        self.focusMinutes = focusMinutes
        self.shortBreakMinutes = shortBreakMinutes
        self.longBreakMinutes = longBreakMinutes
        self.focusesBeforeLongBreak = focusesBeforeLongBreak
        self.soundsEnabled = Self.bool(for: .soundsEnabled, defaultValue: true, defaults: defaults)
        self.notificationsEnabled = Self.bool(for: .notificationsEnabled, defaultValue: true, defaults: defaults)
        self.autoStartNextSession = Self.bool(for: .autoStartNextSession, defaultValue: false, defaults: defaults)
        self.hoverToOpen = Self.bool(for: .hoverToOpen, defaultValue: true, defaults: defaults)
        self.autoCollapseOnMouseLeave = Self.bool(for: .autoCollapseOnMouseLeave, defaultValue: true, defaults: defaults)
        self.displayProfilePreference = Self.enumValue(for: .displayProfilePreference, defaultValue: .automatic, defaults: defaults)
        self.leftSlotPreference = Self.enumValue(for: .leftSlotPreference, defaultValue: .current, defaults: defaults)
        self.rightSlotPreference = Self.enumValue(for: .rightSlotPreference, defaultValue: .count, defaults: defaults)
        self.centerLabelPreference = Self.enumValue(for: .centerLabelPreference, defaultValue: .focus, defaults: defaults)
        self.stateIndicatorPreference = Self.enumValue(for: .stateIndicatorPreference, defaultValue: .animatedDot, defaults: defaults)
        self.engine = PomodoroEngine(
            durations: PomodoroDurations(
                focus: focusMinutes * 60,
                shortBreak: shortBreakMinutes * 60,
                longBreak: longBreakMinutes * 60,
                focusesBeforeLongBreak: focusesBeforeLongBreak
            ),
            phase: engine.phase,
            completedFocusSessions: engine.completedFocusSessions,
            isRunning: engine.isRunning
        )
    }

    deinit {
        timer?.invalidate()
    }

    public var phaseTitle: String {
        engine.phase.displayName
    }

    public var remainingText: String {
        PomodoroTimeFormatter.string(from: engine.remainingSeconds)
    }

    public var progress: Double {
        engine.progress
    }

    public var isRunning: Bool {
        engine.isRunning
    }

    public var cycleText: String {
        switch engine.phase {
        case .focus:
            return "Session \(focusSessionIndex) of \(engine.durations.focusesBeforeLongBreak)"
        case .shortBreak:
            return "After session \(engine.completedFocusSessions)"
        case .longBreak:
            return "After \(engine.completedFocusSessions) sessions"
        }
    }

    public var sessionTitle: String {
        switch engine.phase {
        case .focus:
            return "Focus session \(focusSessionIndex) of \(engine.durations.focusesBeforeLongBreak)"
        case .shortBreak:
            return "Short break"
        case .longBreak:
            return "Long break"
        }
    }

    public var sessionPrompt: String {
        switch engine.phase {
        case .focus:
            return engine.isRunning ? "Focus in progress" : "Ready to start"
        case .shortBreak:
            return engine.isRunning ? "Break in progress" : "Ready for short break"
        case .longBreak:
            return engine.isRunning ? "Long break in progress" : "Ready for long break"
        }
    }

    private var focusSessionIndex: Int {
        (engine.completedFocusSessions % engine.durations.focusesBeforeLongBreak) + 1
    }

    public func toggleRunning() {
        engine.toggleRunning()
        synchronizeTimer()
    }

    public func reset() {
        engine.reset()
        stopTimer()
    }

    public func skip() {
        let transition = engine.skip()
        playTransitionSound(for: transition)
        synchronizeTimer()
    }

    public func stop() {
        stopTimer()
    }

    private func synchronizeTimer() {
        if engine.isRunning {
            startTimerIfNeeded()
        } else {
            stopTimer()
        }
    }

    private func startTimerIfNeeded() {
        guard timer == nil else {
            return
        }

        let nextTimer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }

        RunLoop.main.add(nextTimer, forMode: .common)
        timer = nextTimer
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        if let transition = engine.tick() {
            playTransitionSound(for: transition)
            if !autoStartNextSession {
                engine.pause()
                stopTimer()
            }
        }
    }

    private func applyDurationsFromSettings() {
        let wasRunning = engine.isRunning
        let currentPhase = engine.phase
        let completedFocusSessions = engine.completedFocusSessions
        engine = PomodoroEngine(
            durations: PomodoroDurations(
                focus: focusMinutes * 60,
                shortBreak: shortBreakMinutes * 60,
                longBreak: longBreakMinutes * 60,
                focusesBeforeLongBreak: focusesBeforeLongBreak
            ),
            phase: currentPhase,
            completedFocusSessions: completedFocusSessions,
            isRunning: wasRunning
        )
        synchronizeTimer()
    }

    private func playTransitionSound(for transition: PomodoroTransition) {
        guard soundsEnabled else {
            return
        }

        soundPlayer.playTransitionSound(for: transition)
    }

    private func persist(_ value: Bool, for key: SettingsKey) {
        UserDefaults.standard.set(value, forKey: key.rawValue)
    }

    private func persist(_ value: Int, for key: SettingsKey) {
        UserDefaults.standard.set(value, forKey: key.rawValue)
    }

    private func persist<Value: RawRepresentable>(_ value: Value, for key: SettingsKey) where Value.RawValue == String {
        UserDefaults.standard.set(value.rawValue, forKey: key.rawValue)
    }

    private static func bool(for key: SettingsKey, defaultValue: Bool, defaults: UserDefaults) -> Bool {
        guard defaults.object(forKey: key.rawValue) != nil else {
            return defaultValue
        }
        return defaults.bool(forKey: key.rawValue)
    }

    private static func integer(for key: SettingsKey, defaultValue: Int, range: ClosedRange<Int>, defaults: UserDefaults) -> Int {
        guard defaults.object(forKey: key.rawValue) != nil else {
            return clamp(defaultValue, in: range)
        }
        return clamp(defaults.integer(forKey: key.rawValue), in: range)
    }

    private static func enumValue<Value: RawRepresentable>(
        for key: SettingsKey,
        defaultValue: Value,
        defaults: UserDefaults
    ) -> Value where Value.RawValue == String {
        guard let rawValue = defaults.string(forKey: key.rawValue),
              let value = Value(rawValue: rawValue) else {
            return defaultValue
        }

        return value
    }

    private static func clamp(_ value: Int, in range: ClosedRange<Int>) -> Int {
        min(max(value, range.lowerBound), range.upperBound)
    }

    private enum SettingsKey: String {
        case focusMinutes = "settings.timer.focusMinutes"
        case shortBreakMinutes = "settings.timer.shortBreakMinutes"
        case longBreakMinutes = "settings.timer.longBreakMinutes"
        case focusesBeforeLongBreak = "settings.timer.focusesBeforeLongBreak"
        case soundsEnabled = "settings.timer.soundsEnabled"
        case notificationsEnabled = "settings.timer.notificationsEnabled"
        case autoStartNextSession = "settings.timer.autoStartNextSession"
        case hoverToOpen = "settings.behavior.hoverToOpen"
        case autoCollapseOnMouseLeave = "settings.behavior.autoCollapseOnMouseLeave"
        case displayProfilePreference = "settings.appearance.displayProfile"
        case leftSlotPreference = "settings.appearance.leftSlot"
        case rightSlotPreference = "settings.appearance.rightSlot"
        case centerLabelPreference = "settings.appearance.centerLabel"
        case stateIndicatorPreference = "settings.appearance.stateIndicator"
    }
}
