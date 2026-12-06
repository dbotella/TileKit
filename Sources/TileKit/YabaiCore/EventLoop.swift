import Foundation

/// yabai-style event kinds the runtime can observe.
public enum YabaiEventKind: String, Sendable, Equatable, CaseIterable {
    case applicationLaunched = "application_launched"
    case applicationTerminated = "application_terminated"
    case applicationFrontSwitched = "application_front_switched"
    case windowCreated = "window_created"
    case windowDestroyed = "window_destroyed"
    case windowFocused = "window_focused"
    case windowMoved = "window_moved"
    case windowResized = "window_resized"
    case windowMinimized = "window_minimized"
    case windowDeminimized = "window_deminimized"
    case windowTitleChanged = "window_title_changed"
    case spaceChanged = "space_changed"
    case displayAdded = "display_added"
    case displayRemoved = "display_removed"
    case displayMoved = "display_moved"
    case displayResized = "display_resized"
    case displayChanged = "display_changed"
    case missionControlEnter = "mission_control_enter"
    case missionControlExit = "mission_control_exit"
}

public struct YabaiEvent: Equatable, Sendable {
    public var kind: YabaiEventKind
    public var windowID: UInt32?
    public var spaceID: UInt64?
    public var processID: pid_t?
    public var timestamp: Date

    public init(
        kind: YabaiEventKind,
        windowID: UInt32? = nil,
        spaceID: UInt64? = nil,
        processID: pid_t? = nil,
        timestamp: Date = Date()
    ) {
        self.kind = kind
        self.windowID = windowID
        self.spaceID = spaceID
        self.processID = processID
        self.timestamp = timestamp
    }
}

/// Synchronous in-process event queue (daemon wiring later).
public final class YabaiEventLoop: @unchecked Sendable {
    public typealias Handler = (YabaiEvent) -> Void

    private var handlers: [YabaiEventKind: [Handler]] = [:]
    private var queue: [YabaiEvent] = []
    public private(set) var processedCount: Int = 0
    public private(set) var isRunning: Bool = false

    public init() {}

    public func on(_ kind: YabaiEventKind, handler: @escaping Handler) {
        handlers[kind, default: []].append(handler)
    }

    public func post(_ event: YabaiEvent) {
        queue.append(event)
    }

    /// Drain queued events once (non-blocking).
    @discardableResult
    public func drain() -> Int {
        var count = 0
        while !queue.isEmpty {
            let event = queue.removeFirst()
            let list = handlers[event.kind] ?? []
            for handler in list {
                handler(event)
            }
            processedCount += 1
            count += 1
        }
        return count
    }

    public func start() {
        isRunning = true
    }

    public func stop() {
        isRunning = false
        queue.removeAll()
    }
}
