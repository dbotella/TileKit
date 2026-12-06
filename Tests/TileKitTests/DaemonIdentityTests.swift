import Testing
@testable import TileKit

@Suite("Daemon process identity")
struct DaemonIdentityTests {
    @Test("matches tilekitd executable path")
    func matchesBinary() {
        #expect(ServiceController.isTilekitdProcessCommand("/Users/me/.build/debug/tilekitd --foreground"))
        #expect(ServiceController.isTilekitdProcessCommand("tilekitd"))
    }

    @Test("rejects grep and unrelated commands")
    func rejectsNoise() {
        #expect(!ServiceController.isTilekitdProcessCommand("grep tilekitd"))
        #expect(!ServiceController.isTilekitdProcessCommand("/usr/bin/grep tilekitd"))
        #expect(!ServiceController.isTilekitdProcessCommand("Cursor Helper tilekitd notes"))
        #expect(!ServiceController.isTilekitdProcessCommand("ps -axo pid=,command="))
    }
}
