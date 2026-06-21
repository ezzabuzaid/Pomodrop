import XCTest
@testable import PomodropCore

final class PomodoroEngineTests: XCTestCase {
    func testStartPauseAndResumeTicksOnlyWhenRunning() {
        var engine = PomodoroEngine(durations: .init(focus: 3, shortBreak: 2, longBreak: 4))

        XCTAssertFalse(engine.isRunning)
        engine.start()
        XCTAssertTrue(engine.isRunning)

        XCTAssertNil(engine.tick())
        XCTAssertEqual(engine.remainingSeconds, 2)

        engine.pause()
        XCTAssertNil(engine.tick())
        XCTAssertEqual(engine.remainingSeconds, 2)

        engine.start()
        XCTAssertNil(engine.tick())
        XCTAssertEqual(engine.remainingSeconds, 1)
    }

    func testResetRestoresCurrentPhaseAndPauses() {
        var engine = PomodoroEngine(durations: .init(focus: 3, shortBreak: 2, longBreak: 4))

        engine.start()
        engine.tick()
        engine.reset()

        XCTAssertFalse(engine.isRunning)
        XCTAssertEqual(engine.phase, .focus)
        XCTAssertEqual(engine.remainingSeconds, 3)
        XCTAssertEqual(engine.completedFocusSessions, 0)
    }

    func testSkipAdvancesToShortBreakAfterFocus() {
        var engine = PomodoroEngine(durations: .init(focus: 3, shortBreak: 2, longBreak: 4))

        let transition = engine.skip()

        XCTAssertFalse(engine.isRunning)
        XCTAssertEqual(transition.from, .focus)
        XCTAssertEqual(transition.to, .shortBreak)
        XCTAssertEqual(engine.phase, .shortBreak)
        XCTAssertEqual(engine.remainingSeconds, 2)
        XCTAssertEqual(engine.completedFocusSessions, 1)
    }

    func testSkipPreservesRunningState() {
        var engine = PomodoroEngine(durations: .init(focus: 3, shortBreak: 2, longBreak: 4))

        engine.start()
        engine.skip()

        XCTAssertTrue(engine.isRunning)
        XCTAssertEqual(engine.phase, .shortBreak)
    }

    func testFocusCompletionTransitionsToShortBreak() {
        var engine = PomodoroEngine(durations: .init(focus: 1, shortBreak: 2, longBreak: 4))
        engine.start()

        let transition = engine.tick()

        XCTAssertEqual(transition?.from, .focus)
        XCTAssertEqual(transition?.to, .shortBreak)
        XCTAssertEqual(engine.phase, .shortBreak)
        XCTAssertEqual(engine.remainingSeconds, 2)
        XCTAssertEqual(engine.completedFocusSessions, 1)
        XCTAssertTrue(engine.isRunning)
    }

    func testFourthFocusCompletionTransitionsToLongBreak() {
        var engine = PomodoroEngine(durations: .init(focus: 1, shortBreak: 1, longBreak: 4))
        engine.start()

        for _ in 0..<3 {
            engine.tick()
            XCTAssertEqual(engine.phase, .shortBreak)
            engine.tick()
            XCTAssertEqual(engine.phase, .focus)
        }

        let transition = engine.tick()

        XCTAssertEqual(transition?.from, .focus)
        XCTAssertEqual(transition?.to, .longBreak)
        XCTAssertEqual(engine.phase, .longBreak)
        XCTAssertEqual(engine.remainingSeconds, 4)
        XCTAssertEqual(engine.completedFocusSessions, 4)
    }

    func testCustomFocusCadenceTransitionsToLongBreak() {
        var engine = PomodoroEngine(durations: .init(focus: 1, shortBreak: 1, longBreak: 4, focusesBeforeLongBreak: 2))
        engine.start()

        engine.tick()
        XCTAssertEqual(engine.phase, .shortBreak)

        engine.tick()
        XCTAssertEqual(engine.phase, .focus)

        let transition = engine.tick()

        XCTAssertEqual(transition?.from, .focus)
        XCTAssertEqual(transition?.to, .longBreak)
        XCTAssertEqual(engine.phase, .longBreak)
        XCTAssertEqual(engine.completedFocusSessions, 2)
    }

    func testLongBreakCompletionReturnsToFocus() {
        var engine = PomodoroEngine(durations: .init(focus: 1, shortBreak: 1, longBreak: 1))
        engine.start()

        for _ in 0..<7 {
            engine.tick()
        }

        XCTAssertEqual(engine.phase, .longBreak)

        let transition = engine.tick()

        XCTAssertEqual(transition?.from, .longBreak)
        XCTAssertEqual(transition?.to, .focus)
        XCTAssertEqual(engine.phase, .focus)
        XCTAssertEqual(engine.remainingSeconds, 1)
    }

    func testTickNeverLeavesNegativeRemainingSeconds() {
        var engine = PomodoroEngine(durations: .init(focus: 1, shortBreak: 1, longBreak: 1))

        engine.start()
        engine.tick(seconds: 100)

        XCTAssertGreaterThanOrEqual(engine.remainingSeconds, 0)
        XCTAssertLessThanOrEqual(engine.progress, 1)
    }
}
