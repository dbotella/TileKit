import Foundation
import Testing
@testable import TileKit

@Suite("Desk recipe store")
struct DeskRecipeStoreTests {
    @Test("round-trips a named desk recipe with slots")
    func roundTrip() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("desk-recipes-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        var store = DeskRecipeStore()
        store.upsert(
            DeskRecipe(
                name: "Dev",
                layout: "main-left",
                mainApp: "Cursor",
                gap: 8,
                ratio: 0.65,
                spaceID: 1177,
                slots: [
                    DeskRecipeSlot(cellIndex: 0, ownerName: "Cursor", bundleID: "com.cursor", zone: "main"),
                    DeskRecipeSlot(cellIndex: 1, ownerName: "Ghostty", bundleID: "com.ghostty", zone: "stack"),
                ]
            )
        )
        try store.save(to: url)
        let loaded = DeskRecipeStore.loadOrEmpty(from: url)
        #expect(loaded.schemaVersion == DeskRecipeStore.currentSchemaVersion)
        #expect(loaded.recipes.count == 1)
        #expect(loaded.recipe(named: "Dev")?.mainApp == "Cursor")
        #expect(loaded.recipe(named: "Dev")?.slots.count == 2)
        #expect(loaded.recipe(named: "Dev")?.slots[0].bundleID == "com.cursor")
        #expect(loaded.recipe(named: "Dev")?.intent.structure == .main)
    }

    @Test("migrates legacy v1 JSON without schemaVersion or cellIndex")
    func migratesLegacyV1() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("desk-recipes-legacy-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        let legacy = """
        {"recipes":[{"id":"AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE","name":"Old","layout":"quarters","mainApp":"Safari","gap":8,"ratio":0.5,"slots":[{"id":"11111111-1111-1111-1111-111111111111","ownerName":"Safari","zone":"main"},{"id":"22222222-2222-2222-2222-222222222222","ownerName":"Terminal","zone":"stack"}],"updatedAt":728000000}]}
        """
        try Data(legacy.utf8).write(to: url)

        let loaded = DeskRecipeStore.loadOrEmpty(from: url)
        #expect(loaded.schemaVersion == DeskRecipeStore.currentSchemaVersion)
        #expect(loaded.recipes.count == 1)
        let recipe = try #require(loaded.recipe(named: "Old"))
        #expect(recipe.slots.count == 2)
        #expect(recipe.slots[0].cellIndex == 0)
        #expect(recipe.slots[1].cellIndex == 1)
        #expect(recipe.slots[0].ownerName == "Safari")
        #expect(recipe.emptyCellBehavior == .leaveEmpty)
        #expect(recipe.overflowBehavior == .leaveUntiled)
    }

    @Test("duplicate and rename preserve distinct identities")
    func duplicateAndRename() {
        var store = DeskRecipeStore()
        let original = DeskRecipe(name: "Dev", layout: "bsp", slots: [
            DeskRecipeSlot(cellIndex: 0, ownerName: "A", bundleID: "a"),
        ])
        store.upsert(original)
        let copy = store.duplicate(id: original.id, newName: "Dev copy")
        #expect(copy != nil)
        #expect(store.recipes.count == 2)
        #expect(store.recipe(named: "Dev copy")?.id != original.id)
        #expect(store.recipe(named: "Dev copy")?.layout == "bsp")

        var renamed = store.recipe(named: "Dev copy")!
        renamed.name = "Infra"
        store.upsert(renamed)
        #expect(store.recipe(named: "Infra") != nil)
        #expect(store.recipe(named: "Dev copy") == nil)
    }
}
