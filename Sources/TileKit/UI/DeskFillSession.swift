import Foundation

/// Snap Assist–style fill: pick windows into layout cells in order.
public struct DeskFillSession: Equatable, Sendable {
    public var kind: LayoutKind
    public var cellCount: Int
    public var pool: [DeskRecipeWindowCandidate]
    /// cell index → window id
    public private(set) var assignments: [Int: UInt32]
    public private(set) var focusCell: Int

    public init(
        kind: LayoutKind,
        cellCount: Int,
        pool: [DeskRecipeWindowCandidate],
        assignments: [Int: UInt32] = [:],
        focusCell: Int = 0
    ) {
        self.kind = kind
        self.cellCount = max(1, cellCount)
        self.pool = pool
        self.assignments = assignments
        self.focusCell = min(max(0, focusCell), max(0, self.cellCount - 1))
    }

    public var isComplete: Bool {
        (0..<cellCount).allSatisfy { assignments[$0] != nil }
    }

    public var remaining: [DeskRecipeWindowCandidate] {
        let used = Set(assignments.values)
        return pool.filter { !used.contains($0.windowID) }
    }

    public var orderedWindowIDs: [UInt32] {
        (0..<cellCount).compactMap { assignments[$0] }
    }

    public func assignment(for cell: Int) -> UInt32? {
        assignments[cell]
    }

    @discardableResult
    public mutating func assign(windowID: UInt32) -> Bool {
        guard remaining.contains(where: { $0.windowID == windowID }) else { return false }
        guard focusCell >= 0, focusCell < cellCount else { return false }
        assignments[focusCell] = windowID
        advanceFocus()
        return true
    }

    public mutating func skip() {
        // Leave the current cell empty and move forward (Snap Assist “next zone”).
        guard focusCell < cellCount - 1 else { return }
        focusCell += 1
    }

    public mutating func clearFocus() {
        assignments[focusCell] = nil
    }

    private mutating func advanceFocus() {
        if let next = (0..<cellCount).first(where: { assignments[$0] == nil }) {
            focusCell = next
        } else {
            focusCell = min(focusCell + 1, cellCount - 1)
        }
    }
}
