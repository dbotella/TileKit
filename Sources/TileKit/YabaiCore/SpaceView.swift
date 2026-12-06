import Foundation

/// yabai `enum view_type` — layout mode for a Space.
public enum SpaceLayoutMode: String, Sendable, Equatable, Codable, CaseIterable {
    case bsp
    case stack
    case float
}

/// Per-Space tiling view — port of yabai `struct view`.
public final class SpaceView: @unchecked Sendable {
    public let spaceID: UInt64
    public var layout: SpaceLayoutMode
    public var paddingTop: Double
    public var paddingBottom: Double
    public var paddingLeft: Double
    public var paddingRight: Double
    public var gap: Double
    public var splitRatio: Double
    public var autoBalance: Bool
    public var childPlacement: BSPChildPlacement
    public private(set) var displayBounds: LayoutRect
    public private(set) var session: BSPSession

    public init(
        spaceID: UInt64,
        displayBounds: LayoutRect,
        layout: SpaceLayoutMode = .bsp,
        gap: Double = 0,
        splitRatio: Double = 0.5,
        autoBalance: Bool = true,
        paddingTop: Double = 0,
        paddingBottom: Double = 0,
        paddingLeft: Double = 0,
        paddingRight: Double = 0,
        childPlacement: BSPChildPlacement = .second
    ) {
        self.spaceID = spaceID
        self.layout = layout
        self.gap = max(0, gap)
        self.splitRatio = min(0.9, max(0.1, splitRatio))
        self.autoBalance = autoBalance
        self.paddingTop = max(0, paddingTop)
        self.paddingBottom = max(0, paddingBottom)
        self.paddingLeft = max(0, paddingLeft)
        self.paddingRight = max(0, paddingRight)
        self.childPlacement = childPlacement
        self.displayBounds = displayBounds
        let work = Self.inset(displayBounds, top: paddingTop, bottom: paddingBottom, left: paddingLeft, right: paddingRight)
        self.session = BSPSession(
            workArea: work,
            gap: gap,
            splitRatio: splitRatio,
            autoBalance: autoBalance,
            childPlacement: childPlacement
        )
    }

    public var workArea: LayoutRect { session.workArea }

    public func setDisplayBounds(_ bounds: LayoutRect) {
        displayBounds = bounds
        rebuildWorkArea()
    }

    public func setPadding(top: Double? = nil, bottom: Double? = nil, left: Double? = nil, right: Double? = nil) {
        if let top { paddingTop = max(0, top) }
        if let bottom { paddingBottom = max(0, bottom) }
        if let left { paddingLeft = max(0, left) }
        if let right { paddingRight = max(0, right) }
        rebuildWorkArea()
    }

    public func setGap(_ value: Double) {
        gap = max(0, value)
        session.gap = gap
    }

    public func reconcile(windowIDs: [UInt32]) {
        switch layout {
        case .bsp:
            session.reconcile(with: windowIDs)
        case .stack:
            session.reconcile(with: windowIDs)
            if let first = windowIDs.first {
                _ = session.zoom(first)
            } else {
                _ = session.zoom(nil)
            }
        case .float:
            // Float mode: clear BSP membership; frames come from AX as-is.
            for id in session.orderedWindowIDs() {
                _ = session.remove(id)
            }
            _ = session.zoom(nil)
        }
    }

    public func frames() -> [UInt32: LayoutRect] {
        switch layout {
        case .bsp:
            return session.frames()
        case .stack:
            guard let focused = session.zoomedWindowID ?? session.firstLeafWindowID() else { return [:] }
            return [focused: workArea]
        case .float:
            return [:]
        }
    }

    private func rebuildWorkArea() {
        let work = Self.inset(
            displayBounds,
            top: paddingTop,
            bottom: paddingBottom,
            left: paddingLeft,
            right: paddingRight
        )
        session.setWorkArea(work)
        session.gap = gap
        session.splitRatio = splitRatio
        session.autoBalance = autoBalance
        session.childPlacement = childPlacement
    }

    private static func inset(
        _ rect: LayoutRect,
        top: Double,
        bottom: Double,
        left: Double,
        right: Double
    ) -> LayoutRect {
        LayoutRect(
            x: rect.x + left,
            y: rect.y + top,
            width: max(0, rect.width - left - right),
            height: max(0, rect.height - top - bottom)
        )
    }
}
