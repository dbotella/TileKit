import Testing
@testable import TileKit

@Suite("Layout engine")
struct LayoutEngineTests {

    private let area = LayoutRect(x: 0, y: 0, width: 1200, height: 800)

    private func windows(_ count: Int, minWidth: Double = 0, minHeight: Double = 0) -> [LayoutWindow] {
        (0..<count).map { index in
            LayoutWindow(
                id: UInt32(index + 1),
                orderKey: UInt64(index),
                minSize: LayoutSize(width: minWidth, height: minHeight)
            )
        }
    }

    @Test("columns splits work area into equal vertical strips")
    func columnsEqual() {
        let plan = LayoutEngine.compute(
            kind: .columns,
            workArea: area,
            windows: windows(3),
            config: .init(gap: 0, padding: .zero, mainRatio: 0.5)
        )
        #expect(plan.frames.count == 3)
        #expect(plan.unmatched.isEmpty)
        #expect(plan.frames[1] == LayoutRect(x: 0, y: 0, width: 400, height: 800))
        #expect(plan.frames[2] == LayoutRect(x: 400, y: 0, width: 400, height: 800))
        #expect(plan.frames[3] == LayoutRect(x: 800, y: 0, width: 400, height: 800))
    }

    @Test("rows splits work area into equal horizontal strips")
    func rowsEqual() {
        let plan = LayoutEngine.compute(
            kind: .rows,
            workArea: area,
            windows: windows(2),
            config: .init(gap: 0, padding: .zero, mainRatio: 0.5)
        )
        #expect(plan.frames[1] == LayoutRect(x: 0, y: 0, width: 1200, height: 400))
        #expect(plan.frames[2] == LayoutRect(x: 0, y: 400, width: 1200, height: 400))
    }

    @Test("grid uses near-square columns then rows")
    func gridSquare() {
        // Rectangle tileAll: columns = ceil(sqrt(n)), rows = ceil(n/columns)
        let plan = LayoutEngine.compute(
            kind: .grid,
            workArea: area,
            windows: windows(4),
            config: .init(gap: 0, padding: .zero, mainRatio: 0.5)
        )
        #expect(plan.frames.count == 4)
        #expect(plan.frames[1] == LayoutRect(x: 0, y: 0, width: 600, height: 400))
        #expect(plan.frames[2] == LayoutRect(x: 600, y: 0, width: 600, height: 400))
        #expect(plan.frames[3] == LayoutRect(x: 0, y: 400, width: 600, height: 400))
        #expect(plan.frames[4] == LayoutRect(x: 600, y: 400, width: 600, height: 400))
    }

    @Test("main-left gives primary pane the configured ratio")
    func mainLeft() {
        let plan = LayoutEngine.compute(
            kind: .mainLeft,
            workArea: area,
            windows: windows(3),
            config: .init(gap: 0, padding: .zero, mainRatio: 0.65)
        )
        #expect(plan.frames[1] == LayoutRect(x: 0, y: 0, width: 780, height: 800))
        #expect(plan.frames[2] == LayoutRect(x: 780, y: 0, width: 420, height: 400))
        #expect(plan.frames[3] == LayoutRect(x: 780, y: 400, width: 420, height: 400))
    }

    @Test("main-right mirrors main-left")
    func mainRight() {
        let plan = LayoutEngine.compute(
            kind: .mainRight,
            workArea: area,
            windows: windows(2),
            config: .init(gap: 0, padding: .zero, mainRatio: 0.6)
        )
        #expect(plan.frames[1] == LayoutRect(x: 480, y: 0, width: 720, height: 800))
        #expect(plan.frames[2] == LayoutRect(x: 0, y: 0, width: 480, height: 800))
    }

    @Test("padding shrinks usable area before tiling")
    func paddingInsets() {
        let plan = LayoutEngine.compute(
            kind: .columns,
            workArea: area,
            windows: windows(1),
            config: .init(gap: 0, padding: LayoutEdgeInsets(top: 10, left: 20, bottom: 30, right: 40), mainRatio: 0.5)
        )
        #expect(plan.frames[1] == LayoutRect(x: 20, y: 10, width: 1140, height: 760))
    }

    @Test("inner gaps separate tiles without overflowing work area")
    func gapsBetweenTiles() {
        let plan = LayoutEngine.compute(
            kind: .columns,
            workArea: LayoutRect(x: 0, y: 0, width: 210, height: 100),
            windows: windows(2),
            config: .init(gap: 10, padding: .zero, mainRatio: 0.5)
        )
        #expect(plan.frames[1] == LayoutRect(x: 0, y: 0, width: 100, height: 100))
        #expect(plan.frames[2] == LayoutRect(x: 110, y: 0, width: 100, height: 100))
    }

    @Test("supports negative display origin")
    func negativeOrigin() {
        let plan = LayoutEngine.compute(
            kind: .columns,
            workArea: LayoutRect(x: -1920, y: 100, width: 1920, height: 1080),
            windows: windows(2),
            config: .init(gap: 0, padding: .zero, mainRatio: 0.5)
        )
        #expect(plan.frames[1] == LayoutRect(x: -1920, y: 100, width: 960, height: 1080))
        #expect(plan.frames[2] == LayoutRect(x: -960, y: 100, width: 960, height: 1080))
    }

    @Test("orders windows by orderKey regardless of input order")
    func deterministicOrder() {
        let shuffled = [
            LayoutWindow(id: 9, orderKey: 2, minSize: .zero),
            LayoutWindow(id: 7, orderKey: 0, minSize: .zero),
            LayoutWindow(id: 8, orderKey: 1, minSize: .zero),
        ]
        let plan = LayoutEngine.compute(
            kind: .columns,
            workArea: area,
            windows: shuffled,
            config: .init(gap: 0, padding: .zero, mainRatio: 0.5)
        )
        #expect(plan.frames[7]?.x == 0)
        #expect(plan.frames[8]?.x == 400)
        #expect(plan.frames[9]?.x == 800)
    }

    @Test("single window fills usable area")
    func singleWindow() {
        let plan = LayoutEngine.compute(
            kind: .grid,
            workArea: area,
            windows: windows(1),
            config: .init(gap: 20, padding: LayoutEdgeInsets(top: 5, left: 5, bottom: 5, right: 5), mainRatio: 0.5)
        )
        #expect(plan.frames[1] == LayoutRect(x: 5, y: 5, width: 1190, height: 790))
    }

    @Test("empty window list yields empty plan")
    func emptyWindows() {
        let plan = LayoutEngine.compute(
            kind: .columns,
            workArea: area,
            windows: [],
            config: .init(gap: 0, padding: .zero, mainRatio: 0.5)
        )
        #expect(plan.frames.isEmpty)
        #expect(plan.unmatched.isEmpty)
    }

    @Test("windows that cannot meet minimum size are unmatched")
    func minimumSizeUnmatched() {
        let plan = LayoutEngine.compute(
            kind: .columns,
            workArea: LayoutRect(x: 0, y: 0, width: 300, height: 100),
            windows: windows(3, minWidth: 200, minHeight: 50),
            config: .init(gap: 0, padding: .zero, mainRatio: 0.5)
        )
        #expect(plan.frames.isEmpty)
        #expect(plan.unmatched.count == 3)
    }

    @Test("clamps mainRatio into (0, 1)")
    func clampsRatio() {
        let plan = LayoutEngine.compute(
            kind: .mainLeft,
            workArea: area,
            windows: windows(2),
            config: .init(gap: 0, padding: .zero, mainRatio: 1.5)
        )
        // Clamped to 0.9 max usable primary share.
        #expect(plan.frames[1]?.width == 1080)
        #expect(plan.frames[2]?.width == 120)
    }
}
