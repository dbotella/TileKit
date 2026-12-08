import Testing
@testable import TileKit

@Suite("Expanded layouts")
struct NewLayoutsTests {
    private let area = LayoutRect(x: 0, y: 0, width: 1200, height: 900)

    @Test("thirds makes three equal columns for three windows")
    func thirdsThree() {
        let plan = LayoutEngine.compute(
            kind: .thirds,
            workArea: area,
            windows: (1...3).map { LayoutWindow(id: UInt32($0), orderKey: UInt64($0)) },
            config: .init(gap: 0)
        )
        #expect(plan.frames.count == 3)
        #expect(plan.frames[1]?.width == 400)
        #expect(plan.frames[2]?.x == 400)
        #expect(plan.frames[3]?.x == 800)
    }

    @Test("two-thirds-left gives primary ~2/3 width")
    func twoThirdsLeft() {
        let plan = LayoutEngine.compute(
            kind: .twoThirdsLeft,
            workArea: area,
            windows: [
                LayoutWindow(id: 1, orderKey: 0),
                LayoutWindow(id: 2, orderKey: 1),
            ],
            config: .init(gap: 0)
        )
        #expect(plan.frames[1]?.width == 800)
        #expect(plan.frames[2]?.width == 400)
    }

    @Test("quarters uses a 2-column packing")
    func quarters() {
        let plan = LayoutEngine.compute(
            kind: .quarters,
            workArea: area,
            windows: (1...4).map { LayoutWindow(id: UInt32($0), orderKey: UInt64($0)) },
            config: .init(gap: 0)
        )
        #expect(plan.frames.count == 4)
        #expect(plan.frames[1]?.width == 600)
        #expect(plan.frames[1]?.height == 450)
        // Column-major: left stack then right stack.
        #expect(plan.frames[2]?.y == 450)
        #expect(plan.frames[3]?.x == 600)
    }

    @Test("sidebar-left keeps a narrow primary")
    func sidebarLeft() {
        let plan = LayoutEngine.compute(
            kind: .sidebarLeft,
            workArea: area,
            windows: [
                LayoutWindow(id: 1, orderKey: 0),
                LayoutWindow(id: 2, orderKey: 1),
            ],
            config: .init(gap: 0)
        )
        #expect(plan.frames[1]!.width < plan.frames[2]!.width)
        #expect(abs(plan.frames[1]!.width - 264) < 1) // 0.22 * 1200
    }

    @Test("registry lists every new layout")
    func registryCoverage() {
        for id in [
            "thirds", "two-thirds-left", "two-thirds-right", "half-left", "half-right",
            "quarters", "sidebar-left", "sidebar-right", "top-banner",
        ] {
            #expect(LayoutRegistry.kind(id: id) != nil)
        }
        #expect(LayoutKind.allCases.count >= 22)
    }
}
