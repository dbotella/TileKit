import Foundation
import Testing
@testable import TileKit

@Suite("Panel text size")
struct PanelTextSizeTests {
    @Test("clamps and steps within 1.0…1.5")
    func clampAndStep() {
        #expect(PanelTextSize.clamped(0.5) == 1.0)
        #expect(PanelTextSize.clamped(2.0) == 1.5)
        #expect(PanelTextSize.increased(from: 1.0) == 1.1)
        #expect(PanelTextSize.increased(from: 1.5) == 1.5)
        #expect(PanelTextSize.decreased(from: 1.0) == 1.0)
        #expect(PanelTextSize.decreased(from: 1.2) == 1.1)
    }
}
