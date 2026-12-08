import Foundation
import Testing
@testable import TileKit

@Suite("Placement reference menu")
struct PlacementReferenceMenuTests {
    @Test("fixed order never re-ranks by context")
    func fixedOrder() {
        let sections = PlacementMenuModel.referenceSections
        #expect(sections.map(\.kind) == [.halves, .corners, .thirds, .size])
        #expect(sections[0].actions == [.leftHalf, .rightHalf, .topHalf, .bottomHalf])
        #expect(sections[1].actions == [.topLeft, .topRight, .bottomLeft, .bottomRight])
        #expect(sections[2].actions == [.firstThird, .centerThird, .lastThird])
        #expect(sections[3].actions == [.maximize, .center])
        #expect(PlacementMenuModel.referenceFlatActions.count == 13)
    }

    @Test("reference shortcut caption shows even when chord is disarmed")
    func shortcutAlwaysVisible() {
        let suite = "tilekit.tests.refmenu.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        PlacementBindingStore.setEnabled(.leftHalf, false, defaults: defaults)
        #expect(PlacementBindingStore.isEnabled(.leftHalf, defaults: defaults) == false)
        #expect(PlacementBindingStore.referenceShortcutLabel(for: .leftHalf, defaults: defaults) == "⌃⌥←")
        #expect(PlacementBindingStore.menuShortcutLabel(for: .leftHalf, defaults: defaults) == nil)
        #expect(PlacementBindingStore.referenceShortcutArmed(for: .leftHalf, defaults: defaults) == false)
        PlacementBindingStore.setEnabled(.leftHalf, true, defaults: defaults)
        #expect(PlacementBindingStore.referenceShortcutArmed(for: .leftHalf, defaults: defaults))
    }
}

@Suite("Layout reference menu")
struct LayoutReferenceMenuTests {
    @Test("fixed category order and members")
    func fixedCategories() {
        let sections = LayoutReferenceMenuModel.sections
        #expect(sections.map(\.id) == ["main", "grid", "dynamic"])
        #expect(sections[0].kinds == [.halfLeft, .twoThirdsLeft, .centerMain])
        #expect(
            LayoutReferenceMenuModel.sections(preferredEdge: .right)[0].kinds
                == [.halfRight, .twoThirdsRight, .centerMain]
        )
        #expect(sections[1].kinds == [.columns, .thirds, .quarters])
        #expect(sections[2].kinds == [.bsp, .stack])
    }

    @Test("grays layouts that need more windows instead of hiding them")
    func grayNotHide() {
        #expect(LayoutReferenceMenuModel.minimumWindowCount(for: .quarters) == 4)
        #expect(LayoutReferenceMenuModel.minimumWindowCount(for: .thirds) == 3)
        #expect(LayoutReferenceMenuModel.minimumWindowCount(for: .columns) == 2)
        #expect(LayoutReferenceMenuModel.minimumWindowCount(for: .halfLeft) == 2)
        #expect(LayoutReferenceMenuModel.minimumWindowCount(for: .bsp) == 1)
        #expect(LayoutReferenceMenuModel.isEnabled(.quarters, windowCount: 3) == false)
        #expect(LayoutReferenceMenuModel.isEnabled(.quarters, windowCount: 4))
        #expect(LayoutReferenceMenuModel.isEnabled(.columns, windowCount: 2))
        #expect(LayoutReferenceMenuModel.disableReason(.quarters, windowCount: 3)?.contains("4") == true)
    }
}
