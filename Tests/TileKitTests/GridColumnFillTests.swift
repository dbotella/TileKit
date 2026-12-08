import Foundation
import Testing
@testable import TileKit

@Suite("Grid column fill direction")
struct GridColumnFillTests {
    private let area = LayoutRect(x: 0, y: 0, width: 1000, height: 600)

    @Test("quarters with 3 windows stacks two on the left today")
    func quartersThreeWindowsLeftHeavy() {
        let plan = LayoutRegistry.previewPlan(
            kind: .quarters,
            workArea: area,
            windowCount: 3,
            config: LayoutConfig(gap: 0, padding: .zero, mainRatio: 0.6)
        )
        let cells = plan.orderedIDs.compactMap { plan.frames[$0] }
        #expect(cells.count == 3)

        // Two cells share the left half (stacked); one occupies the right half.
        let left = cells.filter { $0.x < 100 }
        let right = cells.filter { $0.x >= 500 }
        #expect(left.count == 2)
        #expect(right.count == 1)
        #expect(abs(right[0].height - 600) < 1)
    }

    @Test("right-fill quarters stacks two on the right")
    func quartersThreeWindowsRightHeavy() {
        let plan = LayoutRegistry.previewPlan(
            kind: .quartersRight,
            workArea: area,
            windowCount: 3,
            config: LayoutConfig(gap: 0, padding: .zero, mainRatio: 0.6)
        )
        let cells = plan.orderedIDs.compactMap { plan.frames[$0] }
        #expect(cells.count == 3)

        let left = cells.filter { $0.x < 100 }
        let right = cells.filter { $0.x >= 500 }
        #expect(left.count == 1)
        #expect(right.count == 2)
        #expect(abs(left[0].height - 600) < 1)
    }
}
