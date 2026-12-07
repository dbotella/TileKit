import Foundation
import Testing
@testable import TileKit

@Suite("Placement menu icons")
struct PlacementMenuIconTests {
    @Test("positioning actions have a relative frame inside the unit square")
    func positioningFrames() {
        let left = PlacementMenuIcon.relativeCells(for: .leftHalf)
        #expect(left.count == 1)
        #expect(abs(left[0].width - 0.5) < 0.01)
        #expect(abs(left[0].height - 1.0) < 0.01)
        #expect(abs(left[0].x) < 0.01)

        let br = PlacementMenuIcon.relativeCells(for: .bottomRight)
        #expect(br.count == 1)
        #expect(abs(br[0].x - 0.5) < 0.01)
        #expect(abs(br[0].y - 0.5) < 0.01) // CG top-left: bottom is lower half
        let tr = PlacementMenuIcon.relativeCells(for: .topRight)
        #expect(abs(tr[0].y) < 0.01)

        let mid = PlacementMenuIcon.relativeCells(for: .centerThird)
        #expect(abs(mid[0].x - 1.0 / 3.0) < 0.02)
        #expect(abs(mid[0].width - 1.0 / 3.0) < 0.02)
    }

    @Test("paving actions sketch columns rows and grid")
    func pavingSketches() {
        #expect(PlacementMenuIcon.relativeCells(for: .tileColumns).count == 3)
        #expect(PlacementMenuIcon.relativeCells(for: .tileRows).count == 3)
        #expect(PlacementMenuIcon.relativeCells(for: .tileAll).count == 4)
    }

    @Test("menu groups match Rectangle-style sections")
    func menuGroups() {
        let place = PlacementMenuModel.placeWindowGroups
        #expect(place.map(\.kind) == [.halves, .corners, .thirds, .size])
        #expect(place[0].actions == [.leftHalf, .rightHalf, .topHalf, .bottomHalf])
        #expect(place[1].actions.count == 4)
        #expect(place[2].actions == [.firstThird, .centerThird, .lastThird])
        #expect(place[3].actions == [.maximize, .center])

        let pave = PlacementMenuModel.paveWindowActions
        #expect(pave == [.tileColumns, .tileRows, .tileAll])
    }
}

@Suite("Placement menu visibility")
struct PlacementMenuVisibilityTests {
    private let suiteName = "TileKit.PlacementMenuVisibility.\(UUID().uuidString)"

    private func freshDefaults() -> UserDefaults {
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }

    @Test("master menu flag defaults on; shortcuts stay per-action off")
    func masterDefaults() {
        let defaults = freshDefaults()
        #expect(PlacementBindingStore.showInMenu(defaults: defaults) == true)
        #expect(PlacementBindingStore.isEnabled(.leftHalf, defaults: defaults) == false)
    }

    @Test("menu lists all family actions when master is on")
    func menuListsAllWhenMasterOn() {
        let defaults = freshDefaults()
        PlacementBindingStore.setShowInMenu(true, defaults: defaults)
        let positioning = PlacementBindingStore.menuActions(family: .positioning, defaults: defaults)
        #expect(positioning == PlacementAction.positioningCases)
        let paving = PlacementBindingStore.menuActions(family: .paving, defaults: defaults)
        #expect(paving == PlacementAction.pavingCases)
    }

    @Test("menu lists nothing when master is off")
    func menuEmptyWhenMasterOff() {
        let defaults = freshDefaults()
        PlacementBindingStore.setShowInMenu(false, defaults: defaults)
        #expect(PlacementBindingStore.menuActions(family: .positioning, defaults: defaults).isEmpty)
        #expect(PlacementBindingStore.menuActions(family: .paving, defaults: defaults).isEmpty)
    }

    @Test("shortcut label is only shown when the action shortcut is enabled")
    func shortcutLabelGating() {
        let defaults = freshDefaults()
        #expect(PlacementBindingStore.menuShortcutLabel(for: .leftHalf, defaults: defaults) == nil)
        PlacementBindingStore.setEnabled(.leftHalf, true, defaults: defaults)
        #expect(PlacementBindingStore.menuShortcutLabel(for: .leftHalf, defaults: defaults) == "⌃⌥←")
        #expect(PlacementBindingStore.menuShortcutLabel(for: .tileColumns, defaults: defaults) == nil)
    }
}
