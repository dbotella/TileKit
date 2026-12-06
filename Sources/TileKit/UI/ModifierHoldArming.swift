import Foundation

/// Pure state machine for ⌃⌥ wheel arming + **expert marking**.
///
/// - Beginner: hold cleanly → HUD → release applies.
/// - Expert: flick >threshold or home-row sector before HUD → apply on release (no flash).
/// - Opt-in snaps (arrows, M, C, U/I/J/K, E/F/G): when enabled, contaminate + consume outside HUD.
///   Default off → arrows contaminate and **pass through** (Rectangle coexistence).
public struct ModifierHoldArming: Equatable, Sendable {
    public enum Phase: Equatable, Sendable {
        case idle
        case armed
        case expert
        case holding
        case suppressed
    }

    public enum KeyKind: Equatable, Sendable {
        case panelChord
        /// ZQSD / Space — TileKit expert sector (consumed once committed).
        case expertSector(LayoutWheelSector)
        /// Arrows / other apps’ ⌃⌥ chords — pass through while armed.
        case foreignShortcut
        /// R / Tab / Return / Esc — only while holding.
        case wheelControl
        case other
    }

    public enum Effect: Equatable, Sendable {
        case none
        case scheduleBegin
        case cancelScheduled
        case beginHold
        case commitExpert
        case cancelHold
        case endApply
        case endExpertApply(LayoutWheelSector)
    }

    public private(set) var phase: Phase = .idle
    public private(set) var pendingSector: LayoutWheelSector?

    public init(phase: Phase = .idle, pendingSector: LayoutWheelSector? = nil) {
        self.phase = phase
        self.pendingSector = pendingSector
    }

    /// Only swallow keys once the wheel owns the gesture (HUD up or expert committed).
    public var shouldConsumeKeys: Bool {
        phase == .holding || phase == .expert
    }

    public mutating func modifiersChanged(active: Bool) -> Effect {
        if active {
            switch phase {
            case .idle:
                phase = .armed
                pendingSector = nil
                return .scheduleBegin
            case .armed, .expert, .holding, .suppressed:
                return .none
            }
        } else {
            let previous = phase
            let sector = pendingSector
            phase = .idle
            pendingSector = nil
            switch previous {
            case .holding:
                return .endApply
            case .expert:
                if let sector {
                    return .endExpertApply(sector)
                }
                return .none
            case .armed:
                return .cancelScheduled
            case .suppressed, .idle:
                return .none
            }
        }
    }

    public mutating func delayElapsed() -> Effect {
        guard phase == .armed else { return .none }
        phase = .holding
        return .beginHold
    }

    /// Relative pointer from hold origin (right+, down+). Commits expert past `threshold`.
    public mutating func pointerMoved(
        dx: Double,
        dy: Double,
        threshold: Double = 40
    ) -> Effect {
        let distance = (dx * dx + dy * dy).squareRoot()
        guard distance >= threshold else { return .none }
        let sector = Self.sector(dx: dx, dy: dy)
        switch phase {
        case .armed:
            pendingSector = sector
            phase = .expert
            return .commitExpert
        case .expert:
            pendingSector = sector
            return .none
        case .holding, .idle, .suppressed:
            return .none
        }
    }

    public mutating func keyPressed(kind: KeyKind) -> Effect {
        switch kind {
        case .panelChord:
            return suppress(cancelHoldIfNeeded: true)

        case .expertSector(let sector):
            switch phase {
            case .armed:
                pendingSector = sector
                phase = .expert
                return .commitExpert
            case .expert:
                pendingSector = sector
                return .none
            case .holding:
                pendingSector = sector
                return .none
            case .idle, .suppressed:
                return .none
            }

        case .foreignShortcut, .other:
            switch phase {
            case .armed:
                return suppress(cancelHoldIfNeeded: false)
            case .holding, .expert, .idle, .suppressed:
                return .none
            }

        case .wheelControl:
            return .none
        }
    }

    public mutating func suppressAfterApply() {
        phase = .suppressed
        pendingSector = nil
    }

    private mutating func suppress(cancelHoldIfNeeded: Bool) -> Effect {
        switch phase {
        case .armed:
            phase = .suppressed
            pendingSector = nil
            return .cancelScheduled
        case .holding:
            phase = .suppressed
            pendingSector = nil
            return cancelHoldIfNeeded ? .cancelHold : .none
        case .expert:
            phase = .suppressed
            pendingSector = nil
            return .cancelScheduled
        case .idle, .suppressed:
            phase = .suppressed
            pendingSector = nil
            return .none
        }
    }

    public static func sector(dx: Double, dy: Double) -> LayoutWheelSector {
        let distance = (dx * dx + dy * dy).squareRoot()
        if distance < 1 { return .center }
        let ax = abs(dx)
        let ay = abs(dy)
        if ax > ay * 1.2 { return dx >= 0 ? .right : .left }
        if ay > ax * 1.2 { return dy >= 0 ? .bottom : .top }
        let deg = atan2(dy, dx) * 180 / .pi
        switch deg {
        case -45..<45: return .right
        case 45..<135: return .bottom
        case -135 ..< -45: return .top
        default: return .left
        }
    }
}
