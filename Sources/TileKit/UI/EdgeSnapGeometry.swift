import Foundation

/// Windows / Rectangle-style edge zone while dragging a window (AppKit bottom-left coords).
public enum EdgeSnapZone: String, Sendable, Equatable, CaseIterable {
    case leftHalf
    case rightHalf
    case maximize
    case topLeft
    case topRight
    case bottomLeft
    case bottomRight
    case firstThird
    case centerThird
    case lastThird

    public var snapAction: RectangleSnapAction {
        switch self {
        case .leftHalf: return .leftHalf
        case .rightHalf: return .rightHalf
        case .maximize: return .maximize
        case .topLeft: return .topLeft
        case .topRight: return .topRight
        case .bottomLeft: return .bottomLeft
        case .bottomRight: return .bottomRight
        case .firstThird: return .firstThird
        case .centerThird: return .centerThird
        case .lastThird: return .lastThird
        }
    }

    /// Halves invite Snap Assist; quarters / thirds / maximize do not.
    public var offersSnapAssist: Bool {
        switch self {
        case .leftHalf, .rightHalf: return true
        default: return false
        }
    }

    /// On a tiled Space, only promote-main edges apply (quarters / thirds have no pave plan).
    public var isAvailableWhenManaged: Bool {
        switch self {
        case .leftHalf, .rightHalf, .maximize: return true
        default: return false
        }
    }

    /// Free zone offered by Snap Assist after placing this half (nil = no assist).
    public var snapAssistFillZone: EdgeSnapZone? {
        switch self {
        case .leftHalf: return .rightHalf
        case .rightHalf: return .leftHalf
        default: return nil
        }
    }

    public var placementTarget: PlacementCompassTarget {
        switch self {
        case .leftHalf: return PlacementCompassTarget(slot: .left, sizeIndex: 0)
        case .rightHalf: return PlacementCompassTarget(slot: .right, sizeIndex: 0)
        case .maximize: return PlacementCompassTarget(slot: .center, sizeIndex: 0)
        case .topLeft: return PlacementCompassTarget(slot: .topLeft)
        case .topRight: return PlacementCompassTarget(slot: .topRight)
        case .bottomLeft: return PlacementCompassTarget(slot: .bottomLeft)
        case .bottomRight: return PlacementCompassTarget(slot: .bottomRight)
        case .firstThird, .centerThird, .lastThird:
            // Vertical thirds via snap action path (not compass slots).
            return PlacementCompassTarget(slot: .center, sizeIndex: 0)
        }
    }
}

public enum EdgeSnapGeometry {
    public static let defaultThickness: Double = 24
    /// Hold on a shared display seam before it becomes a snap edge.
    public static let sharedEdgeDwell: TimeInterval = 0.45

    public struct Hit: Equatable, Sendable {
        public var zone: EdgeSnapZone
        public var screen: LayoutRect

        public init(zone: EdgeSnapZone, screen: LayoutRect) {
            self.zone = zone
            self.screen = screen
        }
    }

    /// Pure hit-test. `screens` are AppKit visible frames (origin bottom-left).
    public static func hit(
        x: Double,
        y: Double,
        screens: [LayoutRect],
        thickness: Double = defaultThickness,
        allowSharedEdges: Bool = true
    ) -> Hit? {
        guard let screen = screenContaining(x: x, y: y, screens: screens)
            ?? nearestScreen(x: x, y: y, screens: screens)
        else { return nil }

        if !allowSharedEdges, isOnSharedEdge(x: x, y: y, screens: screens, thickness: thickness) {
            return nil
        }

        let left = x <= screen.x + thickness
        let right = x >= screen.x + screen.width - thickness
        let bottom = y <= screen.y + thickness
        let top = y >= screen.y + screen.height - thickness

        if left, top { return Hit(zone: .topLeft, screen: screen) }
        if right, top { return Hit(zone: .topRight, screen: screen) }
        if left, bottom { return Hit(zone: .bottomLeft, screen: screen) }
        if right, bottom { return Hit(zone: .bottomRight, screen: screen) }
        if left { return Hit(zone: .leftHalf, screen: screen) }
        if right { return Hit(zone: .rightHalf, screen: screen) }
        if top { return Hit(zone: .maximize, screen: screen) }
        if bottom {
            let t = (x - screen.x) / max(screen.width, 1)
            if t < 1.0 / 3.0 { return Hit(zone: .firstThird, screen: screen) }
            if t < 2.0 / 3.0 { return Hit(zone: .centerThird, screen: screen) }
            return Hit(zone: .lastThird, screen: screen)
        }
        return nil
    }

    public static func isOnSharedEdge(
        x: Double,
        y: Double,
        screens: [LayoutRect],
        thickness: Double = defaultThickness
    ) -> Bool {
        guard screens.count >= 2 else { return false }
        for i in 0..<screens.count {
            for j in (i + 1)..<screens.count {
                if sharesVerticalSeam(screens[i], screens[j], x: x, y: y, thickness: thickness) {
                    return true
                }
                if sharesHorizontalSeam(screens[i], screens[j], x: x, y: y, thickness: thickness) {
                    return true
                }
            }
        }
        return false
    }

    public static func isMovingNotResizing(
        start: LayoutRect,
        current: LayoutRect,
        epsilon: Double = 2
    ) -> Bool {
        let sameSize =
            abs(start.width - current.width) <= epsilon
            && abs(start.height - current.height) <= epsilon
        let moved =
            abs(start.x - current.x) > epsilon
            || abs(start.y - current.y) > epsilon
        return sameSize && moved
    }

    // MARK: - Private

    private static func screenContaining(x: Double, y: Double, screens: [LayoutRect]) -> LayoutRect? {
        screens.first { rect in
            x >= rect.x && x <= rect.x + rect.width
                && y >= rect.y && y <= rect.y + rect.height
        }
    }

    private static func nearestScreen(x: Double, y: Double, screens: [LayoutRect]) -> LayoutRect? {
        screens.min { a, b in
            distance(x: x, y: y, to: a) < distance(x: x, y: y, to: b)
        }
    }

    private static func distance(x: Double, y: Double, to rect: LayoutRect) -> Double {
        let cx = min(max(x, rect.x), rect.x + rect.width)
        let cy = min(max(y, rect.y), rect.y + rect.height)
        let dx = x - cx
        let dy = y - cy
        return dx * dx + dy * dy
    }

    private static func sharesVerticalSeam(
        _ a: LayoutRect,
        _ b: LayoutRect,
        x: Double,
        y: Double,
        thickness: Double
    ) -> Bool {
        let aRight = a.x + a.width
        let bRight = b.x + b.width
        let seam: Double?
        if abs(aRight - b.x) <= 1 { seam = aRight }
        else if abs(bRight - a.x) <= 1 { seam = bRight }
        else { seam = nil }
        guard let seam else { return false }
        guard abs(x - seam) <= thickness else { return false }
        let yMin = max(a.y, b.y)
        let yMax = min(a.y + a.height, b.y + b.height)
        return y >= yMin - thickness && y <= yMax + thickness
    }

    private static func sharesHorizontalSeam(
        _ a: LayoutRect,
        _ b: LayoutRect,
        x: Double,
        y: Double,
        thickness: Double
    ) -> Bool {
        let aTop = a.y + a.height
        let bTop = b.y + b.height
        let seam: Double?
        if abs(aTop - b.y) <= 1 { seam = aTop }
        else if abs(bTop - a.y) <= 1 { seam = bTop }
        else { seam = nil }
        guard let seam else { return false }
        guard abs(y - seam) <= thickness else { return false }
        let xMin = max(a.x, b.x)
        let xMax = min(a.x + a.width, b.x + b.width)
        return x >= xMin - thickness && x <= xMax + thickness
    }
}
