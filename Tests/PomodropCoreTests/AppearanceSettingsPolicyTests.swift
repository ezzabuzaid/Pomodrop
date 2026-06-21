import XCTest
@testable import PomodropCore

final class AppearanceSettingsPolicyTests: XCTestCase {
    func testCurrentLeftSlotUsesStateModePreviewControls() {
        let policy = AppearanceSettingsPolicy(leftSlotPreference: .current)

        XCTAssertEqual(policy.previewControlSet, .stateModes)
    }

    func testActiveTimerLeftSlotUsesTimerSnapshotPreviewControls() {
        let policy = AppearanceSettingsPolicy(leftSlotPreference: .activeTimer)

        XCTAssertEqual(policy.previewControlSet, .timerSnapshots)
    }

    func testTimerSnapshotUsesConfiguredDurations() {
        XCTAssertEqual(
            AppearanceTimerPreviewSnapshot.focus.seconds(focusMinutes: 25, shortBreakMinutes: 5, longBreakMinutes: 15),
            25 * 60
        )
        XCTAssertEqual(
            AppearanceTimerPreviewSnapshot.shortBreak.seconds(focusMinutes: 25, shortBreakMinutes: 5, longBreakMinutes: 15),
            5 * 60
        )
        XCTAssertEqual(
            AppearanceTimerPreviewSnapshot.longBreak.seconds(focusMinutes: 25, shortBreakMinutes: 5, longBreakMinutes: 15),
            15 * 60
        )
    }
}
