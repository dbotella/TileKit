import Foundation

/// Ranks placement proposals for the menu: current position first elsewhere, then next useful snaps.
public enum PlacementSuggestionRanker {
    /// Default browse order when the window is free / unmatched.
    public static let defaultOrder: [PlacementAction] = [
        .leftHalf,
        .rightHalf,
        .maximize,
        .topLeft,
        .topRight,
        .bottomLeft,
        .bottomRight,
        .topHalf,
        .bottomHalf,
        .center,
        .firstThird,
        .centerThird,
        .lastThird,
    ]

    public static func suggestions(
        current: PlacementAction?,
        deskManaged: Bool,
        limit: Int = 4
    ) -> [PlacementAction] {
        let ranked = rank(around: current)
        let filtered = ranked.filter { action in
            if action == current { return false }
            if deskManaged { return isManagedCompatible(action) }
            return true
        }
        return Array(filtered.prefix(max(0, limit)))
    }

    /// Whether a positioning action has a tiling equivalent on a managed desk.
    public static func isManagedCompatible(_ action: PlacementAction) -> Bool {
        let target = PlacementCompassTarget(
            slot: slot(for: action),
            sizeIndex: action == .center ? 1 : 0
        )
        return PlacementManagedPlan.isAvailable(target)
    }

    public static func slot(for action: PlacementAction) -> PlacementWheelSlot {
        switch action {
        case .leftHalf, .firstThird: return .left
        case .rightHalf, .lastThird: return .right
        case .topHalf: return .top
        case .bottomHalf: return .bottom
        case .maximize, .center, .centerThird: return .center
        case .topLeft: return .topLeft
        case .topRight: return .topRight
        case .bottomLeft: return .bottomLeft
        case .bottomRight: return .bottomRight
        case .tileColumns, .tileRows, .tileAll: return .center
        }
    }

    private static func rank(around current: PlacementAction?) -> [PlacementAction] {
        guard let current else { return defaultOrder }

        let preferred: [PlacementAction]
        switch current {
        case .leftHalf, .firstThird:
            preferred = [.rightHalf, .maximize, .topLeft, .bottomLeft, .center, .topHalf, .bottomHalf]
        case .rightHalf, .lastThird:
            preferred = [.leftHalf, .maximize, .topRight, .bottomRight, .center, .topHalf, .bottomHalf]
        case .topHalf:
            preferred = [.bottomHalf, .maximize, .topLeft, .topRight, .leftHalf, .rightHalf]
        case .bottomHalf:
            preferred = [.topHalf, .maximize, .bottomLeft, .bottomRight, .leftHalf, .rightHalf]
        case .topLeft:
            preferred = [.topRight, .bottomLeft, .maximize, .leftHalf, .rightHalf]
        case .topRight:
            preferred = [.topLeft, .bottomRight, .maximize, .rightHalf, .leftHalf]
        case .bottomLeft:
            preferred = [.bottomRight, .topLeft, .maximize, .leftHalf, .rightHalf]
        case .bottomRight:
            preferred = [.bottomLeft, .topRight, .maximize, .rightHalf, .leftHalf]
        case .maximize:
            preferred = [.leftHalf, .rightHalf, .center, .topLeft, .topRight]
        case .center, .centerThird:
            preferred = [.maximize, .leftHalf, .rightHalf, .topHalf, .bottomHalf]
        case .tileColumns, .tileRows, .tileAll:
            preferred = defaultOrder
        }

        var seen = Set<PlacementAction>()
        var ordered: [PlacementAction] = []
        for action in preferred + defaultOrder {
            guard seen.insert(action).inserted else { continue }
            ordered.append(action)
        }
        return ordered
    }
}
