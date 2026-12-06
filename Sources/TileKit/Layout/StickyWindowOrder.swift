import Foundation

/// Stable window→slot assignment across reconciles.
/// Existing windows keep their relative order; only membership changes
/// (appear / disappear) and an optional primary promotion mutate the list.
public struct StickyWindowOrder: Equatable, Sendable {
    public private(set) var ids: [UInt32]

    public init(ids: [UInt32] = []) {
        self.ids = ids
    }

    /// - Parameters:
    ///   - incoming: Preferred order for *new* windows only (and seed when empty).
    ///   - primaryID: If set and present, moved to front without reordering the rest.
    @discardableResult
    public mutating func reconcile(
        incoming: [UInt32],
        primaryID: UInt32? = nil
    ) -> [UInt32] {
        let desired = Set(incoming)
        if ids.isEmpty {
            ids = incoming
        } else {
            ids = ids.filter { desired.contains($0) }
            let have = Set(ids)
            for id in incoming where !have.contains(id) {
                ids.append(id)
            }
        }
        if let primaryID, desired.contains(primaryID),
           let index = ids.firstIndex(of: primaryID), index != 0
        {
            ids.remove(at: index)
            ids.insert(primaryID, at: 0)
        }
        return ids
    }

    public mutating func clear() {
        ids = []
    }

    /// Move `id` to slot 0 without changing relative order of the rest.
    public mutating func promote(_ id: UInt32) {
        guard let index = ids.firstIndex(of: id) else {
            ids.insert(id, at: 0)
            return
        }
        if index == 0 { return }
        ids.remove(at: index)
        ids.insert(id, at: 0)
    }
}
