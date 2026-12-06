import Testing
@testable import TileKit

@Suite("Layout advisor")
struct LayoutAdvisorTests {
    @Test("one window prefers monocle; stack shares geometry so is deduped")
    func singleWindow() {
        let suggested = LayoutAdvisor.suggestedKinds(windowCount: 1)
        #expect(suggested.contains(.monocle) || suggested.contains(.stack))
        #expect(!(suggested.contains(.monocle) && suggested.contains(.stack)))
        #expect(!suggested.contains(.grid))
    }

    @Test("two windows prefer halves and main panes")
    func twoWindows() {
        let suggested = LayoutAdvisor.suggestedKinds(windowCount: 2)
        #expect(suggested.contains(.columns) || suggested.contains(.mainLeft) || suggested.contains(.mainRight))
        #expect(LayoutAdvisor.score(kind: .columns, windowCount: 2) >
                LayoutAdvisor.score(kind: .grid, windowCount: 2))
    }

    @Test("four-plus windows favor grid and bsp")
    func manyWindows() {
        let suggested = LayoutAdvisor.suggestedKinds(windowCount: 5)
        #expect(suggested.contains(.grid) || suggested.contains(.bsp))
        #expect(LayoutAdvisor.score(kind: .grid, windowCount: 5) >
                LayoutAdvisor.score(kind: .monocle, windowCount: 5))
    }

    @Test("zero windows suggests unmanaged")
    func emptySpace() {
        let suggested = LayoutAdvisor.suggestedKinds(windowCount: 0)
        #expect(suggested == [.unmanaged])
    }

    @Test("thumbnail cells match live window count")
    func thumbnailUsesCount() {
        let thumb = LayoutThumbnail.make(kind: .columns, windowCount: 4)
        #expect(thumb.cells.count == 4)
        let empty = LayoutThumbnail.make(kind: .bsp, windowCount: 0)
        #expect(empty.cells.isEmpty)
    }
}
