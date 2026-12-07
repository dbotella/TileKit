import Carbon.HIToolbox
import Foundation

/// Status of one Carbon-owned exact binding (ADR 029).
public enum BindingStatus: Sendable, Equatable {
    case active
    case failed(OSStatus)
    case paused

    public var isActive: Bool {
        if case .active = self { return true }
        return false
    }

    public var isHotKeyExists: Bool {
        if case let .failed(status) = self {
            return status == carbonHotKeyExistsStatus
        }
        return false
    }

    public var osStatus: OSStatus? {
        if case let .failed(status) = self { return status }
        return nil
    }
}

/// Stable Carbon chords for panel + Rectangle-style snaps.
public enum CarbonChordCatalog {
    public static let panelT = CarbonChord(
        keyCode: 17,
        control: true,
        option: true,
        shift: false,
        command: false
    )

    public static func chord(for action: RectangleSnapAction) -> CarbonChord {
        CarbonChord(
            keyCode: RectangleSnap.keyCode(for: action),
            control: true,
            option: true,
            shift: false,
            command: false
        )
    }
}

extension RectangleSnap {
    /// Inverse of `action(keycode:)` for Carbon registration.
    public static func keyCode(for action: RectangleSnapAction) -> UInt16 {
        switch action {
        case .leftHalf: return 123
        case .rightHalf: return 124
        case .topHalf: return 126
        case .bottomHalf: return 125
        case .maximize: return 6
        case .center: return 8
        case .topLeft: return 32
        case .topRight: return 34
        case .bottomLeft: return 38
        case .bottomRight: return 40
        case .firstThird: return 14
        case .centerThird: return 3
        case .lastThird: return 5
        }
    }
}

/// Result of a re-enable attempt — caller must schedule a wake when deferred.
public enum TapReenableDecision: Sendable, Equatable {
    case allow
    /// Absolute `ProcessInfo.systemUptime` deadline; re-attempt then or the tap stays dead.
    case deferUntil(TimeInterval)
}

/// Loop-style anti-cascade: at most `maxCount` re-enables in `windowSeconds`, else pause.
/// On pause the caller **must** schedule a deferred re-enable at `pausedUntil` — a disabled
/// tap receives no further events, so nothing else will retry.
public struct TapReenableGuard: Sendable, Equatable {
    public var maxCount: Int
    public var windowSeconds: TimeInterval
    public var pauseSeconds: TimeInterval
    public private(set) var recent: [TimeInterval] = []
    public private(set) var pausedUntil: TimeInterval = 0

    public init(
        maxCount: Int = 5,
        windowSeconds: TimeInterval = 2,
        pauseSeconds: TimeInterval = 2
    ) {
        self.maxCount = maxCount
        self.windowSeconds = windowSeconds
        self.pauseSeconds = pauseSeconds
    }

    public mutating func decide(at now: TimeInterval) -> TapReenableDecision {
        if now < pausedUntil {
            return .deferUntil(pausedUntil)
        }
        recent = recent.filter { now - $0 < windowSeconds }
        if recent.count >= maxCount {
            pausedUntil = now + pauseSeconds
            recent.removeAll()
            return .deferUntil(pausedUntil)
        }
        recent.append(now)
        return .allow
    }

    /// Returns true if a re-enable is allowed at `now` (and records it).
    public mutating func allow(at now: TimeInterval) -> Bool {
        if case .allow = decide(at: now) { return true }
        return false
    }
}

/// Secure Event Input probe (Ghostty / password fields / Terminal menu).
public enum SecureInputProbe {
    public static func isEnabled() -> Bool {
        IsSecureEventInputEnabled()
    }
}
