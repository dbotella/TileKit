import AppKit
import Testing
@testable import TileKit

@Suite("System discovery integration")
struct SystemDiscoveryIntegrationTests {
    @Test("discovers at least one display")
    @MainActor
    func discoversDisplays() {
        let displays = DisplayDiscovery.discover()
        #expect(!displays.isEmpty)
        #expect(displays.contains { $0.isMain })
    }

    @Test("doctor returns version and display data")
    @MainActor
    func doctorSnapshot() {
        let report = SystemDiscovery.doctor()
        #expect(report.version == TileKitVersion.string)
        #expect(!report.displays.isEmpty)
        #expect(!report.macOSVersion.isEmpty)
    }

    @Test("windows enumeration returns CG windows")
    @MainActor
    func discoversWindows() {
        let report = WindowDiscovery.discover()
        // At least the shell / desktop environment usually contributes windows.
        #expect(!report.windows.isEmpty)
    }

    @Test("version command prints version")
    @MainActor
    func versionCommand() {
        var output = ""
        let code = TilectlRunner.run(arguments: ["version"], stdout: { output = $0 }, stderr: { _ in })
        #expect(code == 0)
        #expect(output.contains(TileKitVersion.string))
    }
}
