import Foundation
import Testing
@testable import TileKit

@Suite("Wheel history cursor")
struct WheelHistoryCursorTests {
    @Test("steps through transactions newest-first")
    func steps() {
        // Newest first (matches SpaceUndoHistory.list).
        let txs = [
            UndoTransaction.make(spaceIDs: [1], previousFrames: [2: .init(x: 0, y: 0, width: 20, height: 20)], appliedLayout: "b", previousPolicy: "once"),
            UndoTransaction.make(spaceIDs: [1], previousFrames: [1: .init(x: 0, y: 0, width: 10, height: 10)], appliedLayout: "a", previousPolicy: "once"),
        ]
        var cursor = WheelHistoryCursor(transactions: txs)
        #expect(cursor.index == nil)
        #expect(cursor.step(forward: true)?.appliedLayout == "b")
        #expect(cursor.step(forward: true)?.appliedLayout == "a")
        #expect(cursor.step(forward: false)?.appliedLayout == "b")
        cursor.clear()
        #expect(cursor.current == nil)
    }
}
