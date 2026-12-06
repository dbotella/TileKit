import Testing
@testable import TileKit

@Suite("Layout thumbnails")
struct LayoutThumbnailTests {
    @Test("mutating layouts produce unit-space cells from the real engine")
    func mutatingLayoutsHaveCells() {
        for kind in LayoutKind.allCases where LayoutRegistry.descriptor(for: kind).mutatesWindows {
            let thumb = LayoutThumbnail.make(kind: kind, windowCount: 3)
            #expect(thumb.mutatesWindows)
            #expect(!thumb.cells.isEmpty, "\(kind.rawValue) should have cells")
            for cell in thumb.cells {
                #expect(cell.x >= -0.001)
                #expect(cell.y >= -0.001)
                #expect(cell.maxX <= 1.001)
                #expect(cell.maxY <= 1.001)
                #expect(cell.width > 0)
                #expect(cell.height > 0)
            }
        }
    }

    @Test("float and unmanaged are empty non-mutating thumbnails")
    func nonMutatingEmpty() {
        let float = LayoutThumbnail.make(kind: .float)
        let unmanaged = LayoutThumbnail.make(kind: .unmanaged)
        #expect(float.cells.isEmpty)
        #expect(unmanaged.cells.isEmpty)
        #expect(!float.mutatesWindows)
        #expect(!unmanaged.mutatesWindows)
    }

    @Test("selector lists every built-in layout")
    func selectorCoverage() {
        #expect(LayoutThumbnail.selectorItems.count == LayoutKind.allCases.count)
    }
}
