import Foundation
import Testing
@testable import TileKit

@Suite("Desk fill session")
struct DeskFillSessionTests {
    private let pool: [DeskRecipeWindowCandidate] = [
        .init(windowID: 1, ownerName: "Cursor", bundleID: "com.cursor"),
        .init(windowID: 2, ownerName: "Ghostty", bundleID: "com.ghostty"),
        .init(windowID: 3, ownerName: "Safari", bundleID: "com.apple.Safari"),
    ]

    @Test("fills cells in order and completes")
    func fillInOrder() {
        var fill = DeskFillSession(kind: .columns, cellCount: 3, pool: pool)
        #expect(fill.focusCell == 0)
        let a1 = fill.assign(windowID: 1)
        #expect(a1)
        #expect(fill.focusCell == 1)
        let a2 = fill.assign(windowID: 2)
        #expect(a2)
        let a3 = fill.assign(windowID: 3)
        #expect(a3)
        #expect(fill.isComplete)
        #expect(fill.remaining.isEmpty)
        #expect(fill.orderedWindowIDs == [1, 2, 3])
    }

    @Test("cannot assign the same window twice")
    func noDoubleAssign() {
        var fill = DeskFillSession(kind: .columns, cellCount: 2, pool: pool)
        let first = fill.assign(windowID: 1)
        #expect(first)
        let second = fill.assign(windowID: 1)
        #expect(!second)
        #expect(fill.focusCell == 1)
    }

    @Test("skip advances without assignment")
    func skipCell() {
        var fill = DeskFillSession(kind: .columns, cellCount: 2, pool: pool)
        fill.skip()
        #expect(fill.focusCell == 1)
        #expect(fill.assignment(for: 0) == nil)
    }
}
