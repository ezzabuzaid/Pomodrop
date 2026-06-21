import Foundation

public struct PomodoroDurations: Equatable, Sendable {
    public static let classic = PomodoroDurations(
        focus: 25 * 60,
        shortBreak: 5 * 60,
        longBreak: 15 * 60,
        focusesBeforeLongBreak: 4
    )

    public let focus: Int
    public let shortBreak: Int
    public let longBreak: Int
    public let focusesBeforeLongBreak: Int

    public init(focus: Int, shortBreak: Int, longBreak: Int, focusesBeforeLongBreak: Int = 4) {
        self.focus = max(1, focus)
        self.shortBreak = max(1, shortBreak)
        self.longBreak = max(1, longBreak)
        self.focusesBeforeLongBreak = max(1, focusesBeforeLongBreak)
    }

    public func duration(for phase: PomodoroPhase) -> Int {
        switch phase {
        case .focus:
            focus
        case .shortBreak:
            shortBreak
        case .longBreak:
            longBreak
        }
    }
}

public enum PomodoroPhase: String, CaseIterable, Equatable, Sendable {
    case focus
    case shortBreak
    case longBreak

    public var displayName: String {
        switch self {
        case .focus:
            "Focus"
        case .shortBreak:
            "Short Break"
        case .longBreak:
            "Long Break"
        }
    }
}

public struct PomodoroTransition: Equatable, Sendable {
    public let from: PomodoroPhase
    public let to: PomodoroPhase
    public let completedFocusSessions: Int

    public init(from: PomodoroPhase, to: PomodoroPhase, completedFocusSessions: Int) {
        self.from = from
        self.to = to
        self.completedFocusSessions = completedFocusSessions
    }
}

public struct PomodoroEngine: Equatable, Sendable {
    public let durations: PomodoroDurations
    public private(set) var phase: PomodoroPhase
    public private(set) var remainingSeconds: Int
    public private(set) var completedFocusSessions: Int
    public private(set) var isRunning: Bool

    public init(
        durations: PomodoroDurations = .classic,
        phase: PomodoroPhase = .focus,
        completedFocusSessions: Int = 0,
        isRunning: Bool = false
    ) {
        self.durations = durations
        self.phase = phase
        self.remainingSeconds = durations.duration(for: phase)
        self.completedFocusSessions = max(0, completedFocusSessions)
        self.isRunning = isRunning
    }

    public var totalSecondsForCurrentPhase: Int {
        durations.duration(for: phase)
    }

    public var progress: Double {
        let totalSeconds = Double(totalSecondsForCurrentPhase)
        guard totalSeconds > 0 else {
            return 0
        }

        let elapsedSeconds = totalSeconds - Double(remainingSeconds)
        return min(max(elapsedSeconds / totalSeconds, 0), 1)
    }

    public mutating func start() {
        isRunning = true
    }

    public mutating func pause() {
        isRunning = false
    }

    public mutating func toggleRunning() {
        isRunning.toggle()
    }

    public mutating func reset() {
        isRunning = false
        remainingSeconds = totalSecondsForCurrentPhase
    }

    @discardableResult
    public mutating func skip() -> PomodoroTransition {
        advancePhase(keepRunning: isRunning)
    }

    @discardableResult
    public mutating func tick(seconds: Int = 1) -> PomodoroTransition? {
        guard isRunning, seconds > 0 else {
            return nil
        }

        var unconsumedSeconds = seconds
        var latestTransition: PomodoroTransition?

        while unconsumedSeconds > 0 {
            if remainingSeconds > unconsumedSeconds {
                remainingSeconds -= unconsumedSeconds
                unconsumedSeconds = 0
            } else {
                unconsumedSeconds -= remainingSeconds
                latestTransition = advancePhase(keepRunning: true)
            }
        }

        return latestTransition
    }

    private mutating func advancePhase(keepRunning: Bool) -> PomodoroTransition {
        let previousPhase = phase
        let nextPhase: PomodoroPhase

        if previousPhase == .focus {
            completedFocusSessions += 1
            nextPhase = completedFocusSessions.isMultiple(of: durations.focusesBeforeLongBreak) ? .longBreak : .shortBreak
        } else {
            nextPhase = .focus
        }

        phase = nextPhase
        remainingSeconds = durations.duration(for: nextPhase)
        isRunning = keepRunning

        return PomodoroTransition(
            from: previousPhase,
            to: nextPhase,
            completedFocusSessions: completedFocusSessions
        )
    }
}
