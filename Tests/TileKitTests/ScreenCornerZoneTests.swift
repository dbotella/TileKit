import Foundation
import Testing
@testable import TileKit

@Suite("Screen corner zones")
struct ScreenCornerZoneTests {
    private let screen = LayoutRect(x: 0, y: 0, width: 1440, height: 900)

    @Test("hits the four infinite corners")
    func hitsCorners() {
        #expect(ScreenCornerZone.hit(x: 5, y: 895, in: screen, inset: 24) == .topLeft)
        #expect(ScreenCornerZone.hit(x: 1435, y: 890, in: screen, inset: 24) == .topRight)
        #expect(ScreenCornerZone.hit(x: 10, y: 10, in: screen, inset: 24) == .bottomLeft)
        #expect(ScreenCornerZone.hit(x: 1430, y: 5, in: screen, inset: 24) == .bottomRight)
    }

    @Test("center of screen is not a corner")
    func notCenter() {
        #expect(ScreenCornerZone.hit(x: 720, y: 450, in: screen, inset: 24) == nil)
    }

    @Test("anchor sits inset from the corner")
    func anchor() {
        let a = ScreenCornerZone.topLeft.anchor(in: screen, inset: 120)
        #expect(abs(a.x - 120) < 0.1)
        #expect(abs(a.y - (900 - 120)) < 0.1)
    }
}
