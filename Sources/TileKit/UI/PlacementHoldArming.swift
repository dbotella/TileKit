import Foundation

/// ⌃⌥ droit placement-wheel arming (mirrors tiling hold, separate chord side).
public struct PlacementHoldArming: Equatable, Sendable {
    public enum Phase: Equatable, Sendable {
        case idle
        case armed
        case expert
        case holding
        case suppressed
    }

    public enum Effect: Equatable, Sendable {
        case none
        case scheduleBegin
        case cancelScheduled
        case beginHold
        case commitExpert
        case endApply
        case endExpertApply(PlacementWheelSlot)
        case cancelHold
    }

    public private(set) var phase: Phase = .idle
    public private(set) var pendingSlot: PlacementWheelSlot?

    public init() {}

    public var shouldConsumeKeys: Bool {
        phase == .holding || phase == .expert
    }

    public mutating func modifiersChanged(active: Bool) -> Effect {
        if active {
            switch phase {
            case .idle:
                phase = .armed
                pendingSlot = nil
                return .scheduleBegin
            case .armed, .expert, .holding, .suppressed:
                return .none
            }
        } else {
            let previous = phase
            let slot = pendingSlot
            phase = .idle
            pendingSlot = nil
            switch previous {
            case .holding:
                return .endApply
            case .expert:
                return slot.map { .endExpertApply($0) } ?? .none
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

    public mutating func pointerMoved(dx: Double, dy: Double, threshold: Double = 40) -> Effect {
        let distance = (dx * dx + dy * dy).squareRoot()
        guard distance >= threshold else { return .none }
        let slot = PlacementWheelSession.slot(dx: dx, dy: dy)
        switch phase {
        case .armed:
            pendingSlot = slot
            phase = .expert
            return .commitExpert
        case .expert:
            pendingSlot = slot
            return .none
        case .holding, .idle, .suppressed:
            return .none
        }
    }

    public mutating func suppress() -> Effect {
        let previous = phase
        phase = .suppressed
        pendingSlot = nil
        switch previous {
        case .holding, .expert:
            return .cancelHold
        case .armed:
            return .cancelScheduled
        case .idle, .suppressed:
            return .none
        }
    }

    public mutating func reset() {
        phase = .idle
        pendingSlot = nil
    }
}
