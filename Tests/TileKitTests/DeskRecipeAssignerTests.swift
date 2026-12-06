import Foundation
import Testing
@testable import TileKit

@Suite("Desk recipe assigner")
struct DeskRecipeAssignerTests {
    private let workArea = LayoutRect(x: 0, y: 0, width: 1200, height: 800)

    @Test("assigns windows to cells by bundle id, then owner name")
    func assignByBundleThenName() {
        let recipe = DeskRecipe(
            name: "Dev",
            layout: "columns",
            mainApp: "Cursor",
            slots: [
                DeskRecipeSlot(cellIndex: 0, ownerName: "Cursor", bundleID: "com.todesktop.230313mzl4w4u92"),
                DeskRecipeSlot(cellIndex: 1, ownerName: "Ghostty", bundleID: "com.mitchellh.ghostty"),
                DeskRecipeSlot(cellIndex: 2, ownerName: "Safari", bundleID: "com.apple.Safari"),
            ]
        )
        let windows = [
            DeskRecipeWindowCandidate(windowID: 10, ownerName: "Ghostty", bundleID: "com.mitchellh.ghostty"),
            DeskRecipeWindowCandidate(windowID: 11, ownerName: "Cursor", bundleID: "com.todesktop.230313mzl4w4u92"),
            DeskRecipeWindowCandidate(windowID: 12, ownerName: "Safari", bundleID: "com.apple.Safari"),
        ]
        let result = DeskRecipeAssigner.assign(
            recipe: recipe,
            windows: windows,
            workArea: workArea,
            config: LayoutConfig(gap: 8, padding: .zero, mainRatio: 0.6)
        )
        #expect(result.assignments.count == 3)
        #expect(result.assignments[0].windowID == 11)
        #expect(result.assignments[1].windowID == 10)
        #expect(result.assignments[2].windowID == 12)
        #expect(result.overflow.isEmpty)
        #expect(result.missingApps.isEmpty)
        #expect(result.assignments.allSatisfy { $0.frame.width > 0 && $0.frame.height > 0 })
    }

    @Test("same-app multiple windows get distinct cells without reuse")
    func sameAppMultipleWindows() {
        let recipe = DeskRecipe(
            name: "Term",
            layout: "columns",
            slots: [
                DeskRecipeSlot(cellIndex: 0, ownerName: "Ghostty", bundleID: "com.mitchellh.ghostty"),
                DeskRecipeSlot(cellIndex: 1, ownerName: "Ghostty", bundleID: "com.mitchellh.ghostty"),
            ]
        )
        let windows = [
            DeskRecipeWindowCandidate(windowID: 1, ownerName: "Ghostty", bundleID: "com.mitchellh.ghostty"),
            DeskRecipeWindowCandidate(windowID: 2, ownerName: "Ghostty", bundleID: "com.mitchellh.ghostty"),
        ]
        let result = DeskRecipeAssigner.assign(
            recipe: recipe,
            windows: windows,
            workArea: workArea,
            config: LayoutConfig(gap: 8, padding: .zero, mainRatio: 0.6)
        )
        let ids = Set(result.assignments.compactMap(\.windowID))
        #expect(ids == [1, 2])
        #expect(result.overflow.isEmpty)
    }

    @Test("overflow windows stay unmatched with leaveUntiled policy")
    func overflowLeaveUntiled() {
        let recipe = DeskRecipe(
            name: "Pair",
            layout: "columns",
            overflowBehavior: .leaveUntiled,
            slots: [
                DeskRecipeSlot(cellIndex: 0, ownerName: "A", bundleID: "a"),
                DeskRecipeSlot(cellIndex: 1, ownerName: "B", bundleID: "b"),
            ]
        )
        let windows = [
            DeskRecipeWindowCandidate(windowID: 1, ownerName: "A", bundleID: "a"),
            DeskRecipeWindowCandidate(windowID: 2, ownerName: "B", bundleID: "b"),
            DeskRecipeWindowCandidate(windowID: 3, ownerName: "C", bundleID: "c"),
        ]
        let result = DeskRecipeAssigner.assign(
            recipe: recipe,
            windows: windows,
            workArea: workArea,
            config: LayoutConfig(gap: 8, padding: .zero, mainRatio: 0.6)
        )
        #expect(result.overflow == [3])
        #expect(result.assignments.compactMap(\.windowID).count == 2)
    }

    @Test("missing apps are reported and empty cells stay empty by default")
    func missingAppsLeaveEmpty() {
        let recipe = DeskRecipe(
            name: "Sparse",
            layout: "columns",
            emptyCellBehavior: .leaveEmpty,
            slots: [
                DeskRecipeSlot(cellIndex: 0, ownerName: "Cursor", bundleID: "cursor"),
                DeskRecipeSlot(cellIndex: 1, ownerName: "Ghostty", bundleID: "ghostty"),
            ]
        )
        let windows = [
            DeskRecipeWindowCandidate(windowID: 1, ownerName: "Cursor", bundleID: "cursor"),
        ]
        let result = DeskRecipeAssigner.assign(
            recipe: recipe,
            windows: windows,
            workArea: workArea,
            config: LayoutConfig(gap: 8, padding: .zero, mainRatio: 0.6)
        )
        #expect(result.assignments[0].windowID == 1)
        #expect(result.assignments[1].windowID == nil)
        #expect(result.missingApps.contains("Ghostty") || result.missingApps.contains("ghostty"))
    }

    @Test("fillFromOverflow pulls unmatched windows into empty cells")
    func fillFromOverflow() {
        let recipe = DeskRecipe(
            name: "Fill",
            layout: "columns",
            emptyCellBehavior: .fillFromOverflow,
            slots: [
                DeskRecipeSlot(cellIndex: 0, ownerName: "Cursor", bundleID: "cursor"),
                DeskRecipeSlot(cellIndex: 1, ownerName: "Missing", bundleID: "missing"),
            ]
        )
        let windows = [
            DeskRecipeWindowCandidate(windowID: 1, ownerName: "Cursor", bundleID: "cursor"),
            DeskRecipeWindowCandidate(windowID: 9, ownerName: "Notes", bundleID: "notes"),
        ]
        let result = DeskRecipeAssigner.assign(
            recipe: recipe,
            windows: windows,
            workArea: workArea,
            config: LayoutConfig(gap: 8, padding: .zero, mainRatio: 0.6)
        )
        #expect(result.assignments[0].windowID == 1)
        #expect(result.assignments[1].windowID == 9)
        #expect(result.overflow.isEmpty)
    }
}
