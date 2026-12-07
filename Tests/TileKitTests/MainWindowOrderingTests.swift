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

    @Test("empty preference keeps discovery z-order (front→back), not id sort")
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
        #expect(ordered.map(\.id) == [30, 10, 20])
    }

    @Test("Ghostty smallest id but last in z-order loses primary when no preference")
    func zorderBeatsOldestWindowID() {
        let windows = [
            window(id: 400, owner: "Claude", pid: 40),
            window(id: 300, owner: "ChatGPT", pid: 30),
            window(id: 200, owner: "Grok", pid: 20),
            window(id: 100, owner: "Ghostty", pid: 10),
        ]
        let ordered = MainWindowOrdering.layoutWindows(
            from: windows,
            preference: MainWindowPreference()
        )
        #expect(ordered.first?.id == 400)
        #expect(ordered.map(\.id).last == 100)
    }
}

@Suite("Frontmost PID capture")
struct FrontmostPIDCaptureTests {
    @Test("session intention beats live frontmost on reconcile")
    func sessionBeatsLive() {
        #expect(
            FrontmostPIDCapture.forReconcile(session: 42, live: 99) == 42
        )
        #expect(
            FrontmostPIDCapture.forReconcile(session: nil, live: 99) == 99
        )
        #expect(
            FrontmostPIDCapture.forReconcile(session: nil, live: nil) == nil
        )
    }

    @Test("TileKit bundle IDs are rejected as frontmost candidates")
    func rejectsTileKit() {
        #expect(FrontmostPIDCapture.isTileKitBundleID("local.tilekit.app"))
        #expect(FrontmostPIDCapture.isTileKitBundleID("local.tilekit.daemon"))
        #expect(!FrontmostPIDCapture.isTileKitBundleID("com.mitchellh.ghostty"))
    }
}

@Suite("Main window status / remember policy")
struct MainWindowStatusTests {
    private func win(
        id: UInt32,
        pid: Int32,
        app: String,
        title: String?,
        space: UInt64 = 1
    ) -> WindowInfo {
        WindowInfo(
            id: id,
            pid: pid,
            ownerName: app,
            title: title,
            layer: 0,
            isOnscreen: true,
            frame: RectDTO(x: 0, y: 0, width: 100, height: 100),
            spaceIDs: [space],
            onCurrentSpace: true,
            eligibility: .eligible,
            exclusionReason: nil
        )
    }

    @Test("status with remembered Claude PID selects Claude, not Ghostty (oldest id)")
    func rememberedPIDBeatsOldest() {
        let windows = [
            win(id: 400, pid: 40, app: "Claude", title: "Revue TileKit"),
            win(id: 300, pid: 30, app: "ChatGPT", title: "gpt"),
            win(id: 100, pid: 10, app: "Ghostty", title: "term"),
        ]
        let status = MainWindowService.status(
            spaceID: 1,
            frontmostPID: 40,
            isManaged: false,
            windows: windows
        )
        #expect(status.resolved.source == .frontmost)
        #expect(status.window?.ownerName == "Claude")
        #expect(status.sourceBadgeKey == .mainSourceFollowed)
        #expect(!status.isManaged)
    }

    @Test("status without usable frontmost is guessed top window")
    func guessedTopWhenNoFrontmost() {
        let windows = [
            win(id: 400, pid: 40, app: "Claude", title: "Revue"),
            win(id: 100, pid: 10, app: "Ghostty", title: "term"),
        ]
        let status = MainWindowService.status(
            spaceID: 1,
            frontmostPID: 9_001, // TileKit-like PID with no eligible window
            isManaged: true,
            windows: windows
        )
        #expect(status.resolved.source == .zorder)
        #expect(status.window?.ownerName == "Claude")
        #expect(status.isGuessed)
        #expect(status.sourceBadgeKey == .mainSourceGuessed)
    }

    @Test("truncatedTitle ellipsizes long titles")
    func truncate() {
        #expect(MainWindowService.truncatedTitle(nil) == nil)
        #expect(MainWindowService.truncatedTitle("short") == "short")
        let long = String(repeating: "a", count: 40)
        let cut = MainWindowService.truncatedTitle(long, limit: 10)
        #expect(cut?.hasSuffix("…") == true)
        #expect((cut?.count ?? 0) == 10)
    }
}
