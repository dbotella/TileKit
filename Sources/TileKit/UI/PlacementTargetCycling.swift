import Foundation

/// Cycles the placement-wheel target among a frozen list of window IDs.
public enum PlacementTargetCycling {
    /// Next window id in the ring. `nil` current / unknown → first (forward) or last (back).
    public static func nextID(
        current: UInt32?,
        among ids: [UInt32],
        forward: Bool = true
    ) -> UInt32? {
        guard !ids.isEmpty else { return nil }
        let index: Int
        if let current, let match = ids.firstIndex(of: current) {
            index = match
        } else if forward {
            return ids[0]
        } else {
            return ids[ids.count - 1]
        }
        if forward {
            return ids[(index + 1) % ids.count]
        }
        return ids[(index - 1 + ids.count) % ids.count]
    }
}
