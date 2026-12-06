import Testing
@testable import TileKit

@Suite("Coordinate conversion")
struct CoordinateConversionTests {
    @Test("flips AppKit visible frame into CG top-left space")
    func flipsVisibleFrame() {
        // Primary display 3840x2160; AppKit visibleFrame below menu bar.
        let appKit = LayoutRect(x: 0, y: 95, width: 3840, height: 2034)
        let cg = CoordinateConversion.cgRect(fromAppKit: appKit, primaryMaxY: 2160)
        #expect(cg == LayoutRect(x: 0, y: 31, width: 3840, height: 2034))
        // y_cg = primaryMaxY - appKit.maxY = 2160 - (95+2034) = 31
    }
}
