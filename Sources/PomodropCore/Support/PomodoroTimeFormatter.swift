import Foundation

enum PomodoroTimeFormatter {
    static func string(from seconds: Int) -> String {
        let clampedSeconds = max(0, seconds)
        let minutes = clampedSeconds / 60
        let remainder = clampedSeconds % 60
        return "\(minutes):\(String(format: "%02d", remainder))"
    }
}
