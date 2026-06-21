public enum AppearancePreviewControlSet: Equatable, Sendable {
    case stateModes
    case timerSnapshots
}

public enum AppearanceTimerPreviewSnapshot: String, CaseIterable, Identifiable, Sendable {
    case focus
    case shortBreak
    case longBreak

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .focus:
            "Focus"
        case .shortBreak:
            "Short"
        case .longBreak:
            "Long"
        }
    }

    public func seconds(focusMinutes: Int, shortBreakMinutes: Int, longBreakMinutes: Int) -> Int {
        switch self {
        case .focus:
            focusMinutes * 60
        case .shortBreak:
            shortBreakMinutes * 60
        case .longBreak:
            longBreakMinutes * 60
        }
    }
}

public struct AppearanceSettingsPolicy: Equatable, Sendable {
    public let leftSlotPreference: IslandLeftSlotPreference

    public init(leftSlotPreference: IslandLeftSlotPreference) {
        self.leftSlotPreference = leftSlotPreference
    }

    public var previewControlSet: AppearancePreviewControlSet {
        switch leftSlotPreference {
        case .current:
            .stateModes
        case .activeTimer:
            .timerSnapshots
        }
    }

    public var previewNote: String {
        switch previewControlSet {
        case .stateModes:
            "Preview how the current state appears in the closed island."
        case .timerSnapshots:
            "Preview which timer value appears in the closed island."
        }
    }
}
