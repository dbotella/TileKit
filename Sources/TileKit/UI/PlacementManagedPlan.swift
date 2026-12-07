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
            return .layout(kind: .mainLeft, ratio: target.ratio ?? 0.5)
        case .right:
            return .layout(kind: .mainRight, ratio: target.ratio ?? 0.5)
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
}
