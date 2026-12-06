import Foundation
import Testing
@testable import TileKit

@Suite("Operation coordinator")
struct OperationCoordinatorTests {
    @Test("duplicate apply is rejected while busy")
    func rejectsDuplicate() async throws {
        let coordinator = OperationCoordinator(timeoutSeconds: 2)
        try await coordinator.begin(label: "apply-a")

        do {
            try await coordinator.begin(label: "apply-b")
            #expect(Bool(false), "second begin should throw")
        } catch let error as OperationCoordinatorError {
            #expect(error == .alreadyInFlight)
        }

        await coordinator.finishSucceeded()
        let phase = await coordinator.state.phase
        #expect(phase == .succeeded)
    }

    @Test("timeout fails the operation")
    func timesOut() async throws {
        let coordinator = OperationCoordinator(timeoutSeconds: 0.05)
        try await coordinator.begin(label: "slow")
        do {
            _ = try await coordinator.awaitTimed {
                try await Task.sleep(nanoseconds: 200_000_000)
                return "late"
            }
            #expect(Bool(false), "expected timeout")
        } catch let error as OperationCoordinatorError {
            #expect(error == .timedOut)
        }
        await coordinator.finishFailed(detail: "timed out")
        let phase = await coordinator.state.phase
        #expect(phase == .failed)
    }

    @Test("runExclusive succeeds and sets phase")
    func runExclusiveSucceeds() async throws {
        let coordinator = OperationCoordinator(timeoutSeconds: 2)
        let value = try await coordinator.runExclusive(label: "apply") {
            "ok"
        }
        #expect(value == "ok")
        let phase = await coordinator.state.phase
        #expect(phase == .succeeded)
        let label = await coordinator.state.label
        #expect(label == "apply")
    }

    @Test("cancellation leaves non-success state")
    func cancellation() async throws {
        let coordinator = OperationCoordinator(timeoutSeconds: 2)
        let task = Task {
            try await coordinator.runExclusive(label: "cancel-me") {
                try await Task.sleep(nanoseconds: 500_000_000)
                return "done"
            }
        }
        try? await Task.sleep(nanoseconds: 20_000_000)
        task.cancel()
        do {
            _ = try await task.value
            #expect(Bool(false), "expected cancellation")
        } catch {
            // CancellationError or OperationCoordinatorError.cancelled
        }
        let phase = await coordinator.state.phase
        #expect(phase != .succeeded)
    }
}
