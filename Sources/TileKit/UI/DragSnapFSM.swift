import Foundation

/// Pure drag-to-edge snap state (ADR 028 — lives on the tap thread, no AX).
public enum DragSnapPhase: Equatable, Sendable {
    case idle
    case identifying
    case watching(windowID: UInt32, startFrame: LayoutRect)
    case dragging(windowID: UInt32, zone: EdgeSnapZone?, screen: LayoutRect?)
}

public enum DragSnapEvent: Equatable, Sendable {
    case mouseDown
    case identifyFailed
    case identified(windowID: UInt32, frame: LayoutRect)
    case dragged(
        x: Double,
        y: Double,
        command: Bool,
        screens: [LayoutRect],
        now: TimeInterval,
        currentFrame: LayoutRect?,
        managedDesk: Bool
    )
    case mouseUp
    case cancel
}

public enum DragSnapAction: Equatable, Sendable {
    case requestIdentify
    case showPreview(EdgeSnapZone, LayoutRect)
    case hidePreview
    case apply(windowID: UInt32, zone: EdgeSnapZone, screen: LayoutRect)
    case snapAssist(windowID: UInt32, zone: EdgeSnapZone)
}

public struct DragSnapFSM: Sendable {
    public private(set) var phase: DragSnapPhase = .idle
    /// When the pointer first entered a shared seam (tap-thread clock).
    private var sharedEdgeEnteredAt: TimeInterval?
    private var lastPreviewZone: EdgeSnapZone?
    private var managedDesk = false

    public init() {}

    public mutating func reset() {
        phase = .idle
        sharedEdgeEnteredAt = nil
        lastPreviewZone = nil
        managedDesk = false
    }

    @discardableResult
    public mutating func feed(_ event: DragSnapEvent) -> [DragSnapAction] {
        switch event {
        case .mouseDown:
            guard phase == .idle else { return [] }
            phase = .identifying
            sharedEdgeEnteredAt = nil
            lastPreviewZone = nil
            managedDesk = false
            return [.requestIdentify]

        case .identifyFailed:
            guard phase == .identifying else { return [] }
            reset()
            return []

        case let .identified(windowID, frame):
            guard phase == .identifying else { return [] }
            phase = .watching(windowID: windowID, startFrame: frame)
            return []

        case let .dragged(x, y, command, screens, now, currentFrame, managed):
            managedDesk = managed
            return onDragged(
                x: x, y: y,
                command: command,
                screens: screens,
                now: now,
                currentFrame: currentFrame
            )

        case .mouseUp:
            return onMouseUp()

        case .cancel:
            let hide: [DragSnapAction] = lastPreviewZone == nil ? [] : [.hidePreview]
            reset()
            return hide
        }
    }

    // MARK: - Private

    private mutating func onDragged(
        x: Double,
        y: Double,
        command: Bool,
        screens: [LayoutRect],
        now: TimeInterval,
        currentFrame: LayoutRect?
    ) -> [DragSnapAction] {
        switch phase {
        case .idle, .identifying:
            return []

        case let .watching(windowID, startFrame):
            guard let currentFrame,
                  EdgeSnapGeometry.isMovingNotResizing(start: startFrame, current: currentFrame)
            else { return [] }
            phase = .dragging(windowID: windowID, zone: nil, screen: nil)
            return resolveZone(
                windowID: windowID,
                x: x, y: y,
                command: command,
                screens: screens,
                now: now
            )

        case let .dragging(windowID, _, _):
            return resolveZone(
                windowID: windowID,
                x: x, y: y,
                command: command,
                screens: screens,
                now: now
            )
        }
    }

    private mutating func resolveZone(
        windowID: UInt32,
        x: Double,
        y: Double,
        command: Bool,
        screens: [LayoutRect],
        now: TimeInterval
    ) -> [DragSnapAction] {
        if command {
            sharedEdgeEnteredAt = nil
            phase = .dragging(windowID: windowID, zone: nil, screen: nil)
            if lastPreviewZone != nil {
                lastPreviewZone = nil
                return [.hidePreview]
            }
            return []
        }

        let onShared = EdgeSnapGeometry.isOnSharedEdge(x: x, y: y, screens: screens)
        if onShared {
            if sharedEdgeEnteredAt == nil {
                sharedEdgeEnteredAt = now
            }
        } else {
            sharedEdgeEnteredAt = nil
        }
        let allowShared: Bool = {
            guard onShared, let entered = sharedEdgeEnteredAt else { return true }
            return now - entered >= EdgeSnapGeometry.sharedEdgeDwell
        }()

        var hit = EdgeSnapGeometry.hit(
            x: x, y: y,
            screens: screens,
            allowSharedEdges: allowShared
        )
        if managedDesk, let zone = hit?.zone, !zone.isAvailableWhenManaged {
            hit = nil
        }
        phase = .dragging(windowID: windowID, zone: hit?.zone, screen: hit?.screen)

        if let hit {
            if lastPreviewZone != hit.zone {
                lastPreviewZone = hit.zone
                return [.showPreview(hit.zone, hit.screen)]
            }
            return []
        }
        if lastPreviewZone != nil {
            lastPreviewZone = nil
            return [.hidePreview]
        }
        return []
    }

    private mutating func onMouseUp() -> [DragSnapAction] {
        var actions: [DragSnapAction] = []
        if case let .dragging(windowID, zone?, screen?) = phase {
            actions.append(.apply(windowID: windowID, zone: zone, screen: screen))
            if zone.offersSnapAssist, !managedDesk {
                actions.append(.snapAssist(windowID: windowID, zone: zone))
            }
        }
        if lastPreviewZone != nil {
            actions.insert(.hidePreview, at: 0)
        }
        reset()
        return actions
    }
}
