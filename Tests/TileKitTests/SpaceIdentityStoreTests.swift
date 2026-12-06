import Foundation
import Testing
@testable import TileKit

@Suite("Space identity store")
struct SpaceIdentityStoreTests {
    @Test("round-trips logical names without touching Mission Control")
    func roundTrip() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("TileKitSpaceNames-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let url = dir.appendingPathComponent("space-names.json")
        var store = SpaceIdentityStore()
        #expect(store.name(for: 1177) == nil)
        store.setName("Infrastructure", for: 1177)
        try store.save(to: url)

        let reloaded = try SpaceIdentityStore.load(from: url)
        #expect(reloaded.name(for: 1177) == "Infrastructure")
        #expect(reloaded.displayTitle(spaceID: 1177, fallbackIndex: 3) == "Infrastructure")
        #expect(reloaded.displayTitle(spaceID: 999, fallbackIndex: 2) == "Desktop 2")
    }
}

@Suite("Menu bar glyph")
struct MenuBarGlyphTests {
    @Test("produces template images for active unmanaged and stopped")
    func glyphs() {
        let bsp = MenuBarGlyphRenderer.image(state: .layout(.bsp), windowCount: 3)
        let off = MenuBarGlyphRenderer.image(state: .unmanaged, windowCount: 2)
        let stopped = MenuBarGlyphRenderer.image(state: .daemonStopped, windowCount: 0)
        #expect(bsp.isTemplate)
        #expect(off.isTemplate)
        #expect(stopped.isTemplate)
        #expect(bsp.size.width >= 16)
    }
}
