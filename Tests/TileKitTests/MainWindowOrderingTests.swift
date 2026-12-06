import Foundation
import Testing
@testable import TileKit

@Suite("Main window ordering")
struct MainWindowOrderingTests {
    private func window(
        id: UInt32,
        owner: String,
        pid: Int32 = 1
    ) -> WindowInfo {
        WindowInfo(
            id: id,
            pid: pid,
            ownerName: owner,
            title: nil,
            layer: 0,
            isOnscreen: true,
            frame: RectDTO(x: 0, y: 0, width: 100, height: 100),
            spaceIDs: [1],
            onCurrentSpace: true,
            eligibility: .eligible,
            exclusionReason: nil
        )
    }

    @Test("preferred app gets the primary orderKey")
    func preferredAppIsFirst() {
        let windows = [
            window(id: 10, owner: "Safari", pid: 100),
            window(id: 20, owner: "Cursor", pid: 200),
            window(id: 30, owner: "Ghostty", pid: 300),
        ]
        let ordered = MainWindowOrdering.layoutWindows(
            from: windows,
            preference: MainWindowPreference(mainApp: "Cursor")
        )
        #expect(ordered.map(\.id) == [20, 10, 30])
        #expect(ordered.first?.orderKey == 0)
    }

    @Test("matching is case-insensitive and accepts substring owner names")
    func caseInsensitiveMatch() {
        let windows = [
            window(id: 1, owner: "Ghostty"),
            window(id: 2, owner: "Code"),
        ]
        let ordered = MainWindowOrdering.layoutWindows(
            from: windows,
            preference: MainWindowPreference(mainApp: "ghostty")
        )
        #expect(ordered.map(\.id) == [1, 2])
    }

    @Test("frontmost PID wins when no mainApp is set")
    func frontmostFallback() {
        let windows = [
            window(id: 10, owner: "Safari", pid: 100),
            window(id: 20, owner: "Cursor", pid: 200),
            window(id: 30, owner: "Ghostty", pid: 300),
        ]
        let ordered = MainWindowOrdering.layoutWindows(
            from: windows,
            preference: MainWindowPreference(frontmostPID: 300)
        )
        #expect(ordered.map(\.id) == [30, 10, 20])
    }

    @Test("mainApp beats frontmost when both are present")
    func mainAppBeatsFrontmost() {
        let windows = [
            window(id: 10, owner: "Safari", pid: 100),
            window(id: 20, owner: "Cursor", pid: 200),
            window(id: 30, owner: "Ghostty", pid: 300),
        ]
        let ordered = MainWindowOrdering.layoutWindows(
            from: windows,
            preference: MainWindowPreference(mainApp: "Cursor", frontmostPID: 300)
        )
        #expect(ordered.map(\.id) == [20, 30, 10])
    }

    @Test("main-left geometry places preferred window in the primary pane")
    func mainLeftUsesPreferredPrimary() {
        let windows = [
            window(id: 10, owner: "Safari"),
            window(id: 20, owner: "Cursor"),
            window(id: 30, owner: "Ghostty"),
        ]
        let layoutWindows = MainWindowOrdering.layoutWindows(
            from: windows,
            preference: MainWindowPreference(mainApp: "Ghostty")
        )
        let plan = LayoutEngine.compute(
            kind: .mainLeft,
            workArea: LayoutRect(x: 0, y: 0, width: 1000, height: 800),
            windows: layoutWindows,
            config: LayoutConfig(gap: 0, padding: .zero, mainRatio: 0.6)
        )
        let primary = plan.frames[30]!
        #expect(primary.x == 0)
        #expect(abs(primary.width - 600) < 0.5)
        #expect(plan.orderedIDs.first == 30)
    }

    @Test("empty preference keeps stable id order")
    func stableWithoutPreference() {
        let windows = [
            window(id: 30, owner: "C"),
            window(id: 10, owner: "A"),
            window(id: 20, owner: "B"),
        ]
        let ordered = MainWindowOrdering.layoutWindows(
            from: windows,
            preference: MainWindowPreference()
        )
        #expect(ordered.map(\.id) == [10, 20, 30])
    }
}
