import Foundation
import Testing
@testable import TileKit

@Suite("Undo Space isolation")
struct UndoSpaceIsolationTests {
    @Test("revalidate rejects windows when current Space differs")
    func rejectsWrongSpace() {
        let tx = UndoTransaction.make(
            spaceIDs: [42],
            previousFrames: [9: LayoutRect(x: 0, y: 0, width: 50, height: 50)],
            appliedLayout: "bsp",
            previousPolicy: "dynamic"
        )
        let window = WindowInfo(
            id: 9,
            pid: 1,
            ownerName: "TextEdit",
            title: "Doc",
            layer: 0,
            isOnscreen: true,
            frame: RectDTO(x: 0, y: 0, width: 50, height: 50),
            spaceIDs: [42],
            onCurrentSpace: true,
            eligibility: .eligible,
            exclusionReason: nil
        )
        let valid = SpaceUndoHistory.revalidate(
            transaction: tx,
            windows: [window],
            currentSpaceIDs: [99]
        )
        #expect(valid.isEmpty)
    }

    @Test("revalidate accepts matching Space membership")
    func acceptsMatchingSpace() {
        let tx = UndoTransaction.make(
            spaceIDs: [42],
            previousFrames: [9: LayoutRect(x: 0, y: 0, width: 50, height: 50)],
            appliedLayout: "bsp",
            previousPolicy: "dynamic"
        )
        let window = WindowInfo(
            id: 9,
            pid: 1,
            ownerName: "TextEdit",
            title: "Doc",
            layer: 0,
            isOnscreen: true,
            frame: RectDTO(x: 0, y: 0, width: 50, height: 50),
            spaceIDs: [42],
            onCurrentSpace: true,
            eligibility: .eligible,
            exclusionReason: nil
        )
        let valid = SpaceUndoHistory.revalidate(
            transaction: tx,
            windows: [window],
            currentSpaceIDs: [42]
        )
        #expect(valid.map(\.id) == [9])
    }

    @Test("undone transactions are not listed as available")
    func undoneHidden() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("undo-isolation-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        var history = SpaceUndoHistory(directoryURL: dir, maxPerSpace: 5)
        let tx = UndoTransaction.make(
            spaceIDs: [7],
            previousFrames: [1: LayoutRect(x: 0, y: 0, width: 10, height: 10)],
            appliedLayout: "grid",
            previousPolicy: "unmanaged"
        )
        try history.append(tx)
        #expect(history.latest(for: 7) != nil)
        try history.markUndone(id: tx.id)
        #expect(history.latest(for: 7) == nil)
        #expect(history.list(for: 7).isEmpty)
    }
}
