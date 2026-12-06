import Foundation
import Testing
@testable import TileKit

@Suite("Peek snapshot store")
struct PeekSnapshotStoreTests {
    @Test("round-trips frames")
    func roundTrip() throws {
        let snap: [UInt32: (pid: pid_t, frame: LayoutRect)] = [
            1: (pid: 99, frame: LayoutRect(x: 10, y: 20, width: 300, height: 200)),
        ]
        let store = PeekSnapshotStore.from(snapshot: snap)
        #expect(store.entries.count == 1)
        let back = store.asSnapshot()
        #expect(back[1]?.frame.width == 300)
        #expect(back[1]?.pid == 99)
    }
}
