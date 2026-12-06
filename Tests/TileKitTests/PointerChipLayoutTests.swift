import Foundation
import Testing
@testable import TileKit

@Suite("Pointer chip layout")
struct PointerChipLayoutTests {
    @Test("places chips on a ring around the pointer")
    func ring() {
        let pts = PointerChipLayout.positions(count: 4, centerX: 100, centerY: 200, radius: 50)
        #expect(pts.count == 4)
        let dist = hypot(pts[0].x - 100, pts[0].y - 200)
        #expect(abs(dist - 50) < 0.1)
    }

    @Test("empty pool yields no chips")
    func empty() {
        #expect(PointerChipLayout.positions(count: 0, centerX: 0, centerY: 0).isEmpty)
    }
}
