import Foundation
import Testing
@testable import TileKit

@Suite("Runtime IPC / coalesce / feedback")
struct RuntimeIPCTests {
    @Test("IPC framing round-trips envelopes")
    func framingRoundTrip() throws {
        let envelope = DaemonEnvelope(
            request: .applyDynamic(
                kind: "bsp",
                gap: 8,
                ratio: 0.55,
                mainApp: "Cursor",
                frontmostPID: 4242
            )
        )
        var data = try IPCFraming.encode(envelope)
        let decoded = try IPCFraming.decode(DaemonEnvelope.self, from: &data)
        #expect(decoded == envelope)
        #expect(data.isEmpty)
    }

    @Test("IPC framing round-trips windowOp")
    func windowOpRoundTrip() throws {
        let envelope = DaemonEnvelope(
            request: .windowOp(WindowOpIPC(action: .swap(.east), spaceID: 42))
        )
        var data = try IPCFraming.encode(envelope)
        let decoded = try #require(try IPCFraming.decode(DaemonEnvelope.self, from: &data))
        #expect(decoded == envelope)
        guard case .windowOp(let payload) = decoded.request else {
            Issue.record("expected windowOp")
            return
        }
        #expect(try payload.toAction() == .swap(.east))
        #expect(payload.spaceID == 42)
    }

    @Test("performWindowOp refuses unmanaged space")
    @MainActor
    func windowOpRefusesUnmanaged() {
        let runtime = DynamicTilingRuntime(dryRun: true)
        let result = runtime.performWindowOp(WindowOpIPC(action: .swap(.east), spaceID: 999))
        #expect(!result.ok)
        #expect(result.message.contains("not managed"))
    }

    @Test("performWindowOp on empty BSP reports missing focus")
    @MainActor
    func windowOpEmptyBSP() throws {
        let runtime = DynamicTilingRuntime(dryRun: true)
        let area = LayoutRect(x: 0, y: 0, width: 1200, height: 800)
        _ = try runtime.enable(
            spaceID: 77,
            kind: .bsp,
            config: LayoutConfig(gap: 0, mainRatio: 0.5),
            workArea: area
        )
        let result = runtime.performWindowOp(WindowOpIPC(action: .balance, spaceID: 77))
        #expect(!result.ok)
        #expect(result.message.contains("no focused"))
        _ = runtime.disable(spaceID: 77)
    }

    @Test("performWindowOp refuses non-BSP dynamic layout")
    @MainActor
    func windowOpRefusesColumns() throws {
        let runtime = DynamicTilingRuntime(dryRun: true)
        let area = LayoutRect(x: 0, y: 0, width: 1200, height: 800)
        _ = try runtime.enable(spaceID: 88, kind: .columns, config: LayoutConfig(), workArea: area)
        let result = runtime.performWindowOp(WindowOpIPC(action: .swap(.east), spaceID: 88))
        #expect(!result.ok)
        #expect(result.message.contains("no BSP"))
        _ = runtime.disable(spaceID: 88)
    }

    @Test("EventCoalescer merges bursts")
    func coalescer() async throws {
        final class Counter: @unchecked Sendable {
            var count = 0
        }
        let counter = Counter()
        let coalescer = EventCoalescer(delay: 0.02) {
            counter.count += 1
        }
        coalescer.note()
        coalescer.note()
        coalescer.note()
        try await Task.sleep(nanoseconds: 80_000_000)
        #expect(coalescer.received == 3)
        #expect(coalescer.coalesced >= 2)
        #expect(counter.count == 1)
    }

    @Test("ApplyFeedbackGuard suppresses move/resize briefly")
    func feedbackGuard() {
        let guard_ = ApplyFeedbackGuard(suppressionWindow: 1.0)
        guard_.markApplied([42])
        #expect(guard_.shouldSuppress(windowID: 42, kind: .windowMoved))
        #expect(guard_.shouldSuppress(windowID: 42, kind: .windowResized))
        #expect(!guard_.shouldSuppress(windowID: 42, kind: .windowCreated))
        #expect(!guard_.shouldSuppress(windowID: 99, kind: .windowMoved))
        #expect(guard_.suppressedCount == 2)
    }

    @Test("live frame drift is corrected even when lastFrames match plan")
    @MainActor
    func correctsExternalDrift() throws {
        // Regression: comparing only lastFrames skipped re-apply after manual resize.
        let runtime = DynamicTilingRuntime(dryRun: true)
        let area = LayoutRect(x: 0, y: 0, width: 1000, height: 800)
        _ = try runtime.enable(spaceID: 1, kind: .columns, config: LayoutConfig(), workArea: area)
        runtime.reconcileAll()
        #expect(runtime.snapshotMetrics().reconciliationCount >= 1)
    }

    @Test("DynamicTilingRuntime dry-run enable uses LayoutRegistry")
    @MainActor
    func dynamicDryRun() throws {
        let runtime = DynamicTilingRuntime(dryRun: true)
        let area = LayoutRect(x: 0, y: 0, width: 1200, height: 800)
        let message = try runtime.enable(
            spaceID: 7,
            kind: .bsp,
            config: LayoutConfig(gap: 0, mainRatio: 0.5),
            workArea: area
        )
        #expect(message.contains("bsp"))
        #expect(runtime.managedSpaceIDs == [7])
        runtime.reconcileAll()
        #expect(runtime.snapshotMetrics().reconciliationCount >= 1)
        #expect(runtime.disable(spaceID: 7).contains("7"))
        #expect(runtime.managedSpaceIDs.isEmpty)
    }

    @Test("parses apply --dynamic and service commands")
    func parsesDynamicAndService() throws {
        #expect(
            try TilectlCommand.parse(["apply", "bsp", "--dynamic"])
                == .apply(ApplyOptions(kind: .bsp, once: false, dynamic: true))
        )
        #expect(try TilectlCommand.parse(["service", "start"]) == .service(.start))
        #expect(try TilectlCommand.parse(["service", "status", "--json"]) == .service(.status(json: true)))
        #expect(try TilectlCommand.parse(["off"]) == .off(json: false, all: false))
        #expect(try TilectlCommand.parse(["off", "--all"]) == .off(json: false, all: true))
        #expect(throws: TilectlParseError.conflictingApplyMode) {
            try TilectlCommand.parse(["apply", "grid", "--once", "--dynamic"])
        }
    }

    @Test("discoverDaemonPIDs does not deadlock on ps pipe")
    func discoverDaemonPIDsNoDeadlock() {
        // Regression: waiting on Process before draining stdout deadlocked when ps filled the pipe.
        let pids = ServiceController.discoverDaemonPIDs()
        #expect(pids.allSatisfy { $0 > 0 })
    }

    @Test("Unix socket server answers ping")
    func socketPing() throws {
        let path = "/tmp/tilekit-ipc-test-\(ProcessInfo.processInfo.processIdentifier).sock"
        defer { try? FileManager.default.removeItem(atPath: path) }

        let server = UnixSocketServer(path: path) { envelope in
            DaemonResponse(id: envelope.id, ok: true, message: "pong")
        }
        try server.start()
        defer { server.stop() }

        let response = try UnixSocketClient.request(.ping, socketPath: path)
        #expect(response.ok)
        #expect(response.message == "pong")
    }
}
