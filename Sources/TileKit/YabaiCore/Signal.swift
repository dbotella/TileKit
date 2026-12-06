import Foundation

/// Port of yabai signal labels — emitted as structured notifications.
public enum YabaiSignalLabel: String, Sendable, Equatable, CaseIterable {
    case applicationLaunched = "application_launched"
    case applicationTerminated = "application_terminated"
    case applicationFrontSwitched = "application_front_switched"
    case applicationVisible = "application_visible"
    case applicationHidden = "application_hidden"
    case windowCreated = "window_created"
    case windowDestroyed = "window_destroyed"
    case windowFocused = "window_focused"
    case windowMoved = "window_moved"
    case windowResized = "window_resized"
    case windowMinimized = "window_minimized"
    case windowDeminimized = "window_deminimized"
    case windowTitleChanged = "window_title_changed"
    case spaceCreated = "space_created"
    case spaceDestroyed = "space_destroyed"
    case spaceChanged = "space_changed"
    case displayAdded = "display_added"
    case displayRemoved = "display_removed"
    case displayMoved = "display_moved"
    case displayResized = "display_resized"
    case displayChanged = "display_changed"
    case missionControlEnter = "mission_control_enter"
    case missionControlExit = "mission_control_exit"
    case dockDidRestart = "dock_did_restart"
    case menuBarHiddenChanged = "menu_bar_hidden_changed"
    case systemWoke = "system_woke"
}

public struct YabaiSignal: Equatable, Sendable, Identifiable {
    public var id: String
    public var label: YabaiSignalLabel
    public var action: String
    public var appRegex: String?
    public var titleRegex: String?
    public var active: Bool

    public init(
        id: String = UUID().uuidString,
        label: YabaiSignalLabel,
        action: String,
        appRegex: String? = nil,
        titleRegex: String? = nil,
        active: Bool = true
    ) {
        self.id = id
        self.label = label
        self.action = action
        self.appRegex = appRegex
        self.titleRegex = titleRegex
        self.active = active
    }
}

public struct SignalEmission: Equatable, Sendable {
    public var signalID: String
    public var label: YabaiSignalLabel
    public var action: String
    public var windowID: UInt32?
    public var spaceID: UInt64?
}

/// Collects signal definitions and records emissions (shell exec deferred to daemon).
public final class SignalRegistry: @unchecked Sendable {
    public private(set) var signals: [YabaiSignal] = []
    public private(set) var emissions: [SignalEmission] = []

    public init() {}

    public func add(_ signal: YabaiSignal) {
        signals.append(signal)
    }

    public func remove(id: String) {
        signals.removeAll { $0.id == id }
    }

    @discardableResult
    public func emit(
        _ label: YabaiSignalLabel,
        windowID: UInt32? = nil,
        spaceID: UInt64? = nil,
        appName: String? = nil,
        title: String? = nil
    ) -> [SignalEmission] {
        var fired: [SignalEmission] = []
        for signal in signals where signal.active && signal.label == label {
            if let appRegex = signal.appRegex, let appName,
               appName.range(of: appRegex, options: .regularExpression) == nil
            {
                continue
            }
            if let titleRegex = signal.titleRegex, let title,
               title.range(of: titleRegex, options: .regularExpression) == nil
            {
                continue
            }
            let emission = SignalEmission(
                signalID: signal.id,
                label: label,
                action: signal.action,
                windowID: windowID,
                spaceID: spaceID
            )
            emissions.append(emission)
            fired.append(emission)
        }
        return fired
    }
}
