import Foundation

/// Suppresses self-generated AX move/resize feedback for a short window.
public final class ApplyFeedbackGuard: @unchecked Sendable {
    private var untilByWindow: [UInt32: Date] = [:]
    private let lock = NSLock()
    public var suppressionWindow: TimeInterval
    public private(set) var suppressedCount: Int = 0

    public init(suppressionWindow: TimeInterval = 0.35) {
        self.suppressionWindow = suppressionWindow
    }

    public func markApplied(_ windowIDs: [UInt32], at date: Date = Date()) {
        lock.lock()
        defer { lock.unlock() }
        let until = date.addingTimeInterval(suppressionWindow)
        for id in windowIDs {
            untilByWindow[id] = until
        }
    }

    public func shouldSuppress(windowID: UInt32?, kind: YabaiEventKind, now: Date = Date()) -> Bool {
        guard let windowID else { return false }
        switch kind {
        case .windowMoved, .windowResized:
            break
        default:
            return false
        }
        lock.lock()
        defer { lock.unlock() }
        guard let until = untilByWindow[windowID] else { return false }
        if now <= until {
            suppressedCount += 1
            return true
        }
        untilByWindow.removeValue(forKey: windowID)
        return false
    }
}
