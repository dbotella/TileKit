import Foundation

public enum ScreenCornerZone: String, Sendable, Equatable, CaseIterable {
    case topLeft
    case topRight
    case bottomLeft
    case bottomRight

    /// AppKit-style rect (origin bottom-left).
    public static func hit(
        x: Double,
        y: Double,
        in screen: LayoutRect,
        inset: Double = 28
    ) -> ScreenCornerZone? {
        let left = x <= screen.x + inset
        let right = x >= screen.x + screen.width - inset
        let bottom = y <= screen.y + inset
        let top = y >= screen.y + screen.height - inset
        switch (left, right, top, bottom) {
        case (true, false, true, false): return .topLeft
        case (false, true, true, false): return .topRight
        case (true, false, false, true): return .bottomLeft
        case (false, true, false, true): return .bottomRight
        default: return nil
        }
    }

    /// HUD anchor inset from the corner toward the desk interior.
    public func anchor(in screen: LayoutRect, inset: Double = 160) -> (x: Double, y: Double) {
        switch self {
        case .topLeft:
            return (screen.x + inset, screen.y + screen.height - inset)
        case .topRight:
            return (screen.x + screen.width - inset, screen.y + screen.height - inset)
        case .bottomLeft:
            return (screen.x + inset, screen.y + inset)
        case .bottomRight:
            return (screen.x + screen.width - inset, screen.y + inset)
        }
    }
}
