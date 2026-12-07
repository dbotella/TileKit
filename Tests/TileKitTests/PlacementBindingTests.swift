import Foundation
import Testing
@testable import TileKit

@Suite("Placement bindings")
struct PlacementBindingTests {
    private let suiteName = "TileKit.PlacementBindingTests.\(UUID().uuidString)"

    private func freshDefaults() -> UserDefaults {
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }

    @Test("all placement actions default to off")
    func defaultsOff() {
        let defaults = freshDefaults()
        for action in PlacementAction.allCases {
            #expect(PlacementBindingStore.isEnabled(action, defaults: defaults) == false)
        }
    }

    @Test("per-action enable is independent")
    func independentToggles() {
        let defaults = freshDefaults()
        PlacementBindingStore.setEnabled(.leftHalf, true, defaults: defaults)
        PlacementBindingStore.setEnabled(.tileColumns, true, defaults: defaults)
        #expect(PlacementBindingStore.isEnabled(.leftHalf, defaults: defaults))
        #expect(PlacementBindingStore.isEnabled(.tileColumns, defaults: defaults))
        #expect(PlacementBindingStore.isEnabled(.rightHalf, defaults: defaults) == false)
        #expect(PlacementBindingStore.isEnabled(.tileRows, defaults: defaults) == false)
    }

    @Test("legacy master snap flag migrates every positioning action")
    func legacyMigrationPreservesAllPositioning() {
        let defaults = freshDefaults()
        // Pre-0.21 UserDefaults: single master switch on.
        defaults.set(true, forKey: RectangleSnap.enabledDefaultsKey)
        #expect(defaults.bool(forKey: RectangleSnap.enabledDefaultsKey))

        PlacementBindingStore.migrateLegacyIfNeeded(defaults: defaults)

        for action in PlacementAction.positioningCases {
            #expect(
                PlacementBindingStore.isEnabled(action, defaults: defaults),
                "expected \(action.rawValue) enabled after legacy migration"
            )
        }
        for action in PlacementAction.pavingCases {
            #expect(
                PlacementBindingStore.isEnabled(action, defaults: defaults) == false,
                "paving \(action.rawValue) must stay off"
            )
        }
        #expect(defaults.object(forKey: RectangleSnap.enabledDefaultsKey) == nil)

        // Idempotent: a second pass must not clear the migrated toggles.
        PlacementBindingStore.migrateLegacyIfNeeded(defaults: defaults)
        #expect(PlacementBindingStore.isEnabled(.rightHalf, defaults: defaults))
    }

    @Test("legacy master off stays fully off after migration")
    func legacyMigrationOff() {
        let defaults = freshDefaults()
        defaults.set(false, forKey: RectangleSnap.enabledDefaultsKey)
        PlacementBindingStore.migrateLegacyIfNeeded(defaults: defaults)
        for action in PlacementAction.allCases {
            #expect(PlacementBindingStore.isEnabled(action, defaults: defaults) == false)
        }
    }

    @Test("recover fills missing Rectangle chords when at least one is already on")
    func recoverMissingRectangleChords() {
        let defaults = freshDefaults()
        PlacementBindingStore.setEnabled(.leftHalf, true, defaults: defaults)
        PlacementBindingStore.setEnabled(.center, true, defaults: defaults)
        // Explicit off must stay off.
        PlacementBindingStore.setEnabled(.maximize, false, defaults: defaults)

        PlacementBindingStore.recoverMissingRectangleChordsIfNeeded(defaults: defaults)

        #expect(PlacementBindingStore.isEnabled(.leftHalf, defaults: defaults))
        #expect(PlacementBindingStore.isEnabled(.rightHalf, defaults: defaults))
        #expect(PlacementBindingStore.isEnabled(.topHalf, defaults: defaults))
        #expect(PlacementBindingStore.isEnabled(.bottomHalf, defaults: defaults))
        #expect(PlacementBindingStore.isEnabled(.topLeft, defaults: defaults))
        #expect(PlacementBindingStore.isEnabled(.firstThird, defaults: defaults))
        #expect(PlacementBindingStore.isEnabled(.maximize, defaults: defaults) == false)

        // Idempotent.
        PlacementBindingStore.recoverMissingRectangleChordsIfNeeded(defaults: defaults)
        #expect(PlacementBindingStore.isEnabled(.maximize, defaults: defaults) == false)
    }

    @Test("recover does nothing when every positioning chord is still unset")
    func recoverSkipsWhenNoneEnabled() {
        let defaults = freshDefaults()
        PlacementBindingStore.recoverMissingRectangleChordsIfNeeded(defaults: defaults)
        #expect(PlacementBindingStore.anyPositioningEnabled(defaults: defaults) == false)
    }

    @Test("paving actions expose tilectl once commands")
    func tilectlCommands() {
        #expect(PlacementAction.tileColumns.tilectlOnceCommand == "tilectl apply columns --once")
        #expect(PlacementAction.tileRows.tilectlOnceCommand == "tilectl apply rows --once")
        #expect(PlacementAction.tileAll.tilectlOnceCommand == "tilectl apply grid --once")
        #expect(PlacementAction.leftHalf.tilectlOnceCommand == nil)
    }

    @Test("paving actions map to once layouts")
    func pavingMapsToLayouts() {
        #expect(PlacementAction.tileColumns.onceLayout == .columns)
        #expect(PlacementAction.tileRows.onceLayout == .rows)
        #expect(PlacementAction.tileAll.onceLayout == .grid)
        #expect(PlacementAction.leftHalf.onceLayout == nil)
        #expect(PlacementAction.leftHalf.snapAction == .leftHalf)
        #expect(PlacementAction.tileColumns.snapAction == nil)
    }

    @Test("families split paving and positioning")
    func families() {
        #expect(PlacementAction.tileAll.family == .paving)
        #expect(PlacementAction.tileRows.family == .paving)
        #expect(PlacementAction.tileColumns.family == .paving)
        #expect(PlacementAction.center.family == .positioning)
        #expect(PlacementAction.firstThird.family == .positioning)
        #expect(PlacementAction.allCases.filter { $0.family == .paving }.count == 3)
    }
}

@Suite("Placement catalog")
struct PlacementCatalogTests {
    @Test("catalog lists each placement action separately")
    func individualEntries() {
        let entries = KeybindingCatalog.entries(chrome: .azerty)
        for action in PlacementAction.allCases {
            #expect(
                entries.contains { $0.id == action.catalogID },
                "missing \(action.catalogID)"
            )
        }
        #expect(entries.contains { $0.id == "global.rectOptIn" } == false)
    }

    @Test("paving and positioning are distinct categories")
    func categorySplit() {
        let groups = KeybindingCatalog.groupedByCategory(chrome: .qwerty)
        let ids = Set(groups.map(\.category))
        #expect(ids.contains(.paving))
        #expect(ids.contains(.positioning))
        #expect(!KeybindingCategory.allCases.map(\.rawValue).contains("placement"))

        let pavingIDs = groups.first { $0.category == .paving }!.entries.map(\.id)
        #expect(pavingIDs.contains("placement.tileColumns"))
        #expect(pavingIDs.contains("placement.tileRows"))
        #expect(pavingIDs.contains("placement.tileAll"))
        #expect(pavingIDs.contains("placement.dynamicWheel"))
        #expect(pavingIDs.contains("placement.dynamicGrid"))

        let positioningIDs = groups.first { $0.category == .positioning }!.entries.map(\.id)
        #expect(positioningIDs.contains("placement.leftHalf"))
        #expect(positioningIDs.contains("placement.maximize"))
        #expect(positioningIDs.contains("global.placementWheel"))
        #expect(!positioningIDs.contains(where: { $0.hasPrefix("placement.tile") }))
    }

    @Test("paving tile actions have no default chord")
    func pavingUnassigned() {
        let entries = KeybindingCatalog.entries(chrome: .azerty)
        for id in ["placement.tileColumns", "placement.tileRows", "placement.tileAll"] {
            let entry = entries.first { $0.id == id }
            #expect(entry != nil)
            #expect(entry?.keys.isEmpty == true || entry?.isUnassigned == true)
            #expect(entry?.isToggleable == true)
        }
    }

    @Test("positioning snaps keep Rectangle-compatible chords")
    func positioningChords() {
        let entries = KeybindingCatalog.entries(chrome: .azerty)
        #expect(entries.contains { $0.id == "placement.leftHalf" && $0.keys == ["⌃⌥", "←"] })
        #expect(entries.contains { $0.id == "placement.maximize" && $0.keys == ["⌃⌥", "Z"] })
        #expect(entries.contains { $0.id == "placement.center" && $0.keys == ["⌃⌥", "C"] })
        #expect(entries.contains { $0.id == "placement.topLeft" && $0.keys == ["⌃⌥", "U"] })
        #expect(entries.contains { $0.id == "placement.firstThird" && $0.keys == ["⌃⌥", "E"] })
    }
}
