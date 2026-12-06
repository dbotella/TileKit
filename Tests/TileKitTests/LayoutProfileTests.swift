import Foundation
import Testing
@testable import TileKit

@Suite("Layout profiles")
struct LayoutProfileTests {
    @Test("round-trips JSON profile")
    func roundTrip() throws {
        let profile = LayoutProfile(
            name: "development",
            layout: "main-left",
            mode: .dynamic,
            ratio: 0.65,
            gap: 8,
            padding: 10,
            assignments: [
                ProfileAssignment(app: "Cursor", zone: "main"),
                ProfileAssignment(app: "Ghostty", zone: "secondary-top"),
            ]
        )
        let data = try JSONEncoder().encode(profile)
        let decoded = try JSONDecoder().decode(LayoutProfile.self, from: data)
        #expect(decoded == profile)
        #expect(decoded.layoutKind == .mainLeft)
        #expect(decoded.layoutConfig.gap == 8)
        #expect(decoded.layoutConfig.mainRatio == 0.65)
    }
}
