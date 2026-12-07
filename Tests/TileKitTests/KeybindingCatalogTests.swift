import Foundation
import Testing
@testable import TileKit

@Suite("Keybinding catalog")
struct KeybindingCatalogTests {
    @Test("every context has bindings")
    func contextsCovered() {
        let groups = KeybindingCatalog.grouped(chrome: .azerty)
        let contexts = Set(groups.map(\.context))
        #expect(contexts.contains(.global))
        #expect(contexts.contains(.wheel))
        #expect(contexts.contains(.selector))
        #expect(contexts.contains(.app))
        #expect(!groups.flatMap(\.entries).isEmpty)
    }

    @Test("wheel home-row labels follow chrome")
    func wheelFollowsChrome() {
        let azerty = KeybindingCatalog.entries(chrome: .azerty)
        let qwerty = KeybindingCatalog.entries(chrome: .qwerty)
        let azUp = azerty.first { $0.id == "wheel.grid" }
        let qwUp = qwerty.first { $0.id == "wheel.grid" }
        #expect(azUp?.keys == ["Z"])
        #expect(qwUp?.keys == ["W"])
        #expect(azerty.contains { $0.id == "wheel.main" && $0.keys == ["Q"] })
        #expect(qwerty.contains { $0.id == "wheel.main" && $0.keys == ["A"] })
    }

    @Test("global chords stay stable")
    func globalStable() {
        let entries = KeybindingCatalog.entries(chrome: .qwerty)
        #expect(entries.contains { $0.id == "global.wheel" && $0.keys == ["⌃⌥"] })
        #expect(entries.contains { $0.id == "global.placementWheel" && $0.keys == ["⌃⌥", "⇧"] })
        #expect(entries.contains { $0.id == "global.grid" && $0.keys == ["⌃⌥", "T"] })
        #expect(entries.contains { $0.id == "global.stopTiling" && $0.keys == ["⌃⌥", "O"] })
        #expect(entries.contains { $0.id == "placement.topLeft" && $0.keys == ["⌃⌥", "U"] })
    }

    @Test("context titles are non-empty")
    func titles() {
        for context in KeybindingContext.allCases {
            #expect(!context.title.isEmpty)
        }
    }

    @Test("every entry has a category")
    func categoriesCovered() {
        let entries = KeybindingCatalog.entries(chrome: .azerty)
        #expect(!entries.isEmpty)
        #expect(entries.allSatisfy { !$0.category.title.isEmpty })
        let byCategory = KeybindingCatalog.groupedByCategory(chrome: .azerty)
        #expect(!byCategory.isEmpty)
        #expect(byCategory.flatMap(\.entries).count == entries.count)
    }

    @Test("contextual filter excludes global bindings")
    func contextualFilter() {
        let contextual = KeybindingCatalog.groupedByCategory(
            chrome: .qwerty,
            contexts: [.wheel, .selector]
        )
        let allContextual = contextual.flatMap(\.entries).allSatisfy { $0.context.isContextual }
        #expect(allContextual)
        let searched = KeybindingCatalog.groupedByCategory(chrome: .qwerty, query: "Tab")
        let foundTab = searched.contains { group in group.entries.contains { $0.id == "wheel.tab" } }
        #expect(foundTab)
    }
}
