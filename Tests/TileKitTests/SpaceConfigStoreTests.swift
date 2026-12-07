import Foundation
import Testing
@testable import TileKit

@Suite("Space config store")
struct SpaceConfigStoreTests {
    private var tempURL: URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("space-configs-\(UUID().uuidString).json")
    }

    @Test("round-trips per-Space gap ratio and preferred layout")
    func roundTrip() throws {
        let url = tempURL
        defer { try? FileManager.default.removeItem(at: url) }

        var store = SpaceConfigStore()
        store.set(
            SpaceLayoutConfig(gap: 12, ratio: 0.55, preferredLayout: "bsp", mainApp: "Cursor"),
            for: 1177
        )
        store.set(
            SpaceLayoutConfig(gap: 4, ratio: 0.7, preferredLayout: "grid", mainApp: "Ghostty"),
            for: 1238
        )
        try store.save(to: url)

        let loaded = try SpaceConfigStore.load(from: url)
        #expect(loaded.config(for: 1177)?.gap == 12)
        #expect(loaded.config(for: 1177)?.preferredLayout == "bsp")
        #expect(loaded.config(for: 1177)?.mainApp == "Cursor")
        #expect(loaded.config(for: 1238)?.ratio == 0.7)
        #expect(loaded.config(for: 1238)?.mainApp == "Ghostty")
        #expect(loaded.config(for: 9999) == nil)
    }

    @Test("spaces stay independent when updating one")
    func independentUpdate() throws {
        var store = SpaceConfigStore()
        store.set(SpaceLayoutConfig(gap: 8, ratio: 0.6, preferredLayout: "columns"), for: 1)
        store.set(SpaceLayoutConfig(gap: 16, ratio: 0.5, preferredLayout: "rows"), for: 2)
        store.set(SpaceLayoutConfig(gap: 10, ratio: 0.6, preferredLayout: "bsp"), for: 1)
        #expect(store.config(for: 1)?.gap == 10)
        #expect(store.config(for: 1)?.preferredLayout == "bsp")
        #expect(store.config(for: 2)?.gap == 16)
    }

    @Test("main clear drops both pin and preferred app")
    func clearMainDropsAppAndPin() {
        var store = SpaceConfigStore()
        store.update(
            spaceID: 42,
            mainApp: "Grok Build",
            mainPin: MainWindowPin(windowID: 1, app: "Grok Build")
        )
        #expect(store.config(for: 42)?.mainApp == "Grok Build")
        #expect(store.config(for: 42)?.mainPin != nil)

        store.update(spaceID: 42, clearMainApp: true, clearMainPin: true)
        #expect(store.config(for: 42)?.mainApp == nil)
        #expect(store.config(for: 42)?.mainPin == nil)
    }
}
