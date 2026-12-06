import Foundation
import Testing
@testable import TileKit

@Suite("Space-scoped undo history")
struct SpaceUndoHistoryTests {
    private var tempDir: URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("tilekit-undo-tests-\(UUID().uuidString)", isDirectory: true)
    }

    @Test("histories for two Spaces stay independent")
    func independentSpaces() throws {
        let dir = tempDir
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        var store = SpaceUndoHistory(directoryURL: dir, maxPerSpace: 5)
        let spaceA: UInt64 = 100
        let spaceB: UInt64 = 200

        let txA = UndoTransaction.make(
            spaceIDs: [spaceA],
            previousFrames: [1: LayoutRect(x: 0, y: 0, width: 100, height: 100)],
            appliedLayout: "bsp",
            previousPolicy: "unmanaged"
        )
        let txB = UndoTransaction.make(
            spaceIDs: [spaceB],
            previousFrames: [2: LayoutRect(x: 10, y: 10, width: 200, height: 200)],
            appliedLayout: "grid",
            previousPolicy: "unmanaged"
        )
        try store.append(txA)
        try store.append(txB)

        #expect(store.latest(for: spaceA)?.id == txA.id)
        #expect(store.latest(for: spaceB)?.id == txB.id)
        #expect(store.latest(for: spaceA)?.appliedLayout == "bsp")
        #expect(store.list(for: spaceA).count == 1)
        #expect(store.list(for: spaceB).count == 1)
    }

    @Test("bounds history per Space")
    func boundsPerSpace() throws {
        let dir = tempDir
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        var store = SpaceUndoHistory(directoryURL: dir, maxPerSpace: 2)
        let space: UInt64 = 7
        for i in 0..<4 {
            try store.append(
                UndoTransaction.make(
                    spaceIDs: [space],
                    previousFrames: [UInt32(i): LayoutRect(x: Double(i), y: 0, width: 10, height: 10)],
                    appliedLayout: "columns",
                    previousPolicy: "dynamic"
                )
            )
        }
        #expect(store.list(for: space).count == 2)
    }

    @Test("rejects stale transaction whose windows left the Space")
    func rejectsStaleMembership() {
        let tx = UndoTransaction.make(
            spaceIDs: [42],
            previousFrames: [9: LayoutRect(x: 0, y: 0, width: 50, height: 50)],
            appliedLayout: "bsp",
            previousPolicy: "dynamic"
        )
        let windows: [WindowInfo] = []
        let valid = SpaceUndoHistory.revalidate(transaction: tx, windows: windows, currentSpaceIDs: [42])
        #expect(valid.isEmpty)
    }

    @Test("display name includes layout")
    func displayName() {
        let tx = UndoTransaction.make(
            spaceIDs: [1],
            previousFrames: [:],
            appliedLayout: "thirds",
            previousPolicy: "unmanaged"
        )
        let name = tx.displayName.lowercased()
        #expect(
            name.contains("tiers")
                || name.contains("égaux")
                || name.contains("thirds")
                || name.contains("equal")
        )
    }
}
