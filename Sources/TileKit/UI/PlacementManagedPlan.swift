import Foundation

/// How a compass aim translates when the current Space is dynamically tiled.
public enum PlacementManagedAction: Equatable, Sendable {
    case layout(kind: LayoutKind, ratio: Double?)
}

/// Pure mapping: compass → `main-*` / monocle / center-main. Corners have no tiling equivalent.
public enum PlacementManagedPlan {
    public static func isAvailable(_ target: PlacementCompassTarget) -> Bool {
        resolve(target) != nil
    }

    public static func resolve(_ target: PlacementCompassTarget) -> PlacementManagedAction? {
        switch target.slot {
        case .topLeft, .topRight, .bottomLeft, .bottomRight:
            return nil
        case .left:
            let ratio = target.ratio ?? 0.5
            return .layout(kind: Self.mainKind(edge: .left, ratio: ratio), ratio: ratio)
        case .right:
            let ratio = target.ratio ?? 0.5
            return .layout(kind: Self.mainKind(edge: .right, ratio: ratio), ratio: ratio)
        case .top:
            return .layout(kind: .mainTop, ratio: target.ratio ?? 0.5)
        case .bottom:
            return .layout(kind: .mainBottom, ratio: target.ratio ?? 0.5)
        case .center:
            if target.sizeIndex == 0 {
                return .layout(kind: .monocle, ratio: nil)
            }
            return .layout(kind: .centerMain, ratio: 0.6)
        }
    }

    private static func mainKind(edge: LayoutEdge, ratio: Double) -> LayoutKind {
        switch edge {
        case .left:
            if abs(ratio - 0.5) < 0.02 { return .halfLeft }
            if abs(ratio - (2.0 / 3.0)) < 0.02 { return .twoThirdsLeft }
            return .mainLeft
        case .right:
            if abs(ratio - 0.5) < 0.02 { return .halfRight }
            if abs(ratio - (2.0 / 3.0)) < 0.02 { return .twoThirdsRight }
            return .mainRight
        case .top:
            return .mainTop
        case .bottom:
            return .mainBottom
        }
    }
}
