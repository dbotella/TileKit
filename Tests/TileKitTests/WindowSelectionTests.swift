import Testing
@testable import TileKit

@Suite("Window selection for visible desk")
struct WindowSelectionTests {
    private func window(
        id: UInt32,
        owner: String = "Safari",
        onCurrent: Bool?,
        eligibility: WindowEligibility,
        reason: String? = nil
    ) -> WindowInfo {
        WindowInfo(
            id: id,
            pid: 100,
            ownerName: owner,
            title: nil,
            layer: 0,
            isOnscreen: true,
            frame: RectDTO(x: 0, y: 0, width: 800, height: 600),
            spaceIDs: onCurrent == false ? [99] : [1],
            onCurrentSpace: onCurrent,
            eligibility: eligibility,
            exclusionReason: reason
        )
    }

    @Test("prefers windows marked on the current Space")
    func prefersCurrentSpace() {
        let windows = [
            window(id: 1, onCurrent: true, eligibility: .eligible),
            window(id: 2, onCurrent: false, eligibility: .excluded, reason: "other-space"),
            window(id: 3, onCurrent: nil, eligibility: .eligible),
        ]
        let selected = WindowSelection.eligibleOnVisibleDesk(from: windows)
        #expect(selected.map(\.id) == [1])
    }

    @Test("falls back to unknown membership when none are on-current")
    func fallsBackToUnknown() {
        let windows = [
            window(id: 2, onCurrent: false, eligibility: .excluded, reason: "other-space"),
            window(id: 3, onCurrent: nil, eligibility: .eligible),
        ]
        let selected = WindowSelection.eligibleOnVisibleDesk(from: windows)
        #expect(selected.map(\.id) == [3])
    }

    @Test("after Space switch race, rehabilitates on-screen other-space exclusions")
    func rehabilitatesStaleSpaceMembership() {
        // CG already lists the new desk; SkyLight current IDs still lag → every window is "other-space".
        let windows = [
            window(id: 10, onCurrent: false, eligibility: .excluded, reason: "other-space"),
            window(id: 11, owner: "Terminal", onCurrent: false, eligibility: .excluded, reason: "other-space"),
            window(id: 12, owner: "Dock", onCurrent: false, eligibility: .excluded, reason: "system-owner"),
        ]
        let selected = WindowSelection.eligibleOnVisibleDesk(from: windows)
        #expect(selected.map(\.id) == [10, 11])
    }

    @Test("empty desk stays empty")
    func emptyDesk() {
        let selected = WindowSelection.eligibleOnVisibleDesk(from: [])
        #expect(selected.isEmpty)
    }
}
