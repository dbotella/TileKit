import Foundation

/// Browse prior Space layouts while the wheel is open (Shift+scroll — idea 7).
public struct WheelHistoryCursor: Equatable, Sendable {
    public private(set) var transactions: [UndoTransaction]
    /// `nil` = live wheel choice; `0` = newest transaction.
    public private(set) var index: Int?

    /// - Parameter transactions: Newest first (same order as `SpaceUndoHistory.list`).
    public init(transactions: [UndoTransaction] = []) {
        self.transactions = transactions
        self.index = nil
    }

    public var current: UndoTransaction? {
        guard let index, transactions.indices.contains(index) else { return nil }
        return transactions[index]
    }

    @discardableResult
    public mutating func step(forward: Bool) -> UndoTransaction? {
        guard !transactions.isEmpty else { return nil }
        if let index {
            let next = forward ? index + 1 : index - 1
            if next < 0 {
                self.index = nil
                return nil
            }
            self.index = min(next, transactions.count - 1)
        } else {
            index = forward ? 0 : transactions.count - 1
        }
        return current
    }

    public mutating func clear() {
        index = nil
    }
}
