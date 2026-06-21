import XCTest
@testable import PomodropCore

@MainActor
final class PomodoroStoreDisplayTextTests: XCTestCase {
    override func setUp() {
        super.setUp()
        clearPersistedSettings()
    }

    override func tearDown() {
        clearPersistedSettings()
        super.tearDown()
    }

    func testFocusDisplayTextUsesOneClearSessionPhrase() {
        let store = PomodoroStore(
            engine: PomodoroEngine(
                durations: .init(focus: 60, shortBreak: 30, longBreak: 120)
            )
        )

        XCTAssertEqual(store.cycleText, "Session 1 of 4")
        XCTAssertEqual(store.sessionTitle, "Focus session 1 of 4")
        XCTAssertEqual(store.sessionPrompt, "Ready to start")
    }

    func testBreakDisplayTextUsesBreakPhasePrompt() {
        let store = PomodoroStore(
            engine: PomodoroEngine(
                durations: .init(focus: 60, shortBreak: 30, longBreak: 120),
                phase: .shortBreak,
                completedFocusSessions: 1,
                isRunning: true
            )
        )

        XCTAssertEqual(store.cycleText, "After session 1")
        XCTAssertEqual(store.sessionTitle, "Short break")
        XCTAssertEqual(store.sessionPrompt, "Break in progress")
    }

    private func clearPersistedSettings() {
        [
            "settings.timer.focusMinutes",
            "settings.timer.shortBreakMinutes",
            "settings.timer.longBreakMinutes",
            "settings.timer.focusesBeforeLongBreak",
        ].forEach { UserDefaults.standard.removeObject(forKey: $0) }
    }
}
