import Foundation
import Testing
@testable import TileKit

@Suite("Partial / failed transactions")
struct PartialTransactionTests {
    @Test("failed outcome is excluded from undo list")
    func failedExcludedFromList() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("partial-tx-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        var history = SpaceUndoHistory(directoryURL: dir, maxPerSpace: 5)
        var failed = UndoTransaction.make(
            spaceIDs: [11],
            previousFrames: [1: LayoutRect(x: 0, y: 0, width: 10, height: 10)],
            appliedLayout: "bsp",
            previousPolicy: "unmanaged"
        )
        failed.outcome = .failed
        try history.append(failed)

        let ok = UndoTransaction.make(
            spaceIDs: [11],
            previousFrames: [2: LayoutRect(x: 1, y: 1, width: 20, height: 20)],
            appliedLayout: "grid",
            previousPolicy: "unmanaged"
        )
        try history.append(ok)

        #expect(history.list(for: 11).count == 1)
        #expect(history.latest(for: 11)?.id == ok.id)
        #expect(history.listAll().count == 2)
    }

    @Test("operation phases report busy only while connecting/applying/verifying")
    func phaseBusyFlags() {
        #expect(OperationState(phase: .idle).isBusy == false)
        #expect(OperationState(phase: .connecting).isBusy == true)
        #expect(OperationState(phase: .applying).isBusy == true)
        #expect(OperationState(phase: .verifying).isBusy == true)
        #expect(OperationState(phase: .succeeded).isBusy == false)
        #expect(OperationState(phase: .failed).isBusy == false)
        #expect(OperationState(phase: .cancelled).isBusy == false)
    }

    @Test("finishFailed clears in-flight so a later begin succeeds")
    func daemonFailureLeavesCoordinatorReusable() async throws {
        let coordinator = OperationCoordinator(timeoutSeconds: 1)
        try await coordinator.begin(label: "apply")
        await coordinator.mark(.applying)
        await coordinator.finishFailed(detail: "daemon unreachable")
        let failed = await coordinator.state
        #expect(failed.phase == .failed)
        #expect(failed.detail == "daemon unreachable")
        #expect(failed.isBusy == false)

        try await coordinator.begin(label: "retry")
        await coordinator.finishSucceeded()
        let phase = await coordinator.state.phase
        #expect(phase == .succeeded)
    }
}
