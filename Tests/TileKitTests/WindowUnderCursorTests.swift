import Foundation
import Testing
@testable import TileKit

@Suite("Window under cursor")
struct WindowUnderCursorTests {
    @Test("appKitFrame conversion matches CoordinateConversion")
    func frameFlipRoundTrip() {
        let primaryMaxY = 900.0
        let cg = LayoutRect(x: 100, y: 200, width: 300, height: 150)
        let appKit = CoordinateConversion.appKitRect(fromCG: cg, primaryMaxY: primaryMaxY)
        #expect(abs(appKit.y - (primaryMaxY - 350)) < 0.1)
        #expect(abs(appKit.height - 150) < 0.1)
    }

    @Test("moving detection stays pure")
    func moveDetection() {
        let a = LayoutRect(x: 10, y: 10, width: 100, height: 80)
        let b = LayoutRect(x: 40, y: 10, width: 100, height: 80)
        #expect(EdgeSnapGeometry.isMovingNotResizing(start: a, current: b))
    }
}
