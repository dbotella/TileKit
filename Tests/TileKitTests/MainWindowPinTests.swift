import Foundation
import Testing
@testable import TileKit

@Suite("Main window pin resolve")
struct MainWindowPinTests {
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

    @Test("prefers live windowID on the Space")
    func liveID() {
        let pin = MainWindowPin(windowID: 2, bundleId: "a.b", app: "Ghostty", title: "old")
        let windows = [
            win(id: 1, pid: 10, app: "Ghostty", title: "a"),
            win(id: 2, pid: 11, app: "Ghostty", title: "b"),
        ]
        let resolved = MainWindowPin.resolve(
            pin: pin,
            mainApp: nil,
            windows: windows,
            spaceID: 1,
            frontmostPID: 10,
            bundleIDForPID: { _ in "a.b" }
        )
        #expect(resolved.source == .pin)
        #expect(resolved.window?.id == 2)
    }

    @Test("falls back to same app most-recently-frontmost before title")
    func appBeforeTitle() {
        let pin = MainWindowPin(windowID: 99, bundleId: nil, app: "Ghostty", title: "exact-title")
        let windows = [
            win(id: 1, pid: 10, app: "Ghostty", title: "other"),
            win(id: 2, pid: 11, app: "Ghostty", title: "exact-title"),
        ]
        // Frontmost is pid 10 → window 1, even though title matches window 2.
        let resolved = MainWindowPin.resolve(
            pin: pin,
            mainApp: nil,
            windows: windows,
            spaceID: 1,
            frontmostPID: 10,
            bundleIDForPID: { _ in nil }
        )
        #expect(resolved.source == .pin)
        #expect(resolved.window?.id == 1)
    }

    @Test("title is last resort among same-app candidates")
    func titleLastResort() {
        let pin = MainWindowPin(windowID: 99, bundleId: nil, app: "Ghostty", title: "exact-title")
        let windows = [
            win(id: 1, pid: 10, app: "Ghostty", title: "other"),
            win(id: 2, pid: 11, app: "Ghostty", title: "exact-title"),
        ]
        // No frontmost among Ghostty → title wins.
        let resolved = MainWindowPin.resolve(
            pin: pin,
            mainApp: nil,
            windows: windows,
            spaceID: 1,
            frontmostPID: 999,
            bundleIDForPID: { _ in nil }
        )
        #expect(resolved.window?.id == 2)
    }

    @Test("clear / no pin yields frontmost source")
    func frontmostSource() {
        let windows = [win(id: 5, pid: 50, app: "Cursor", title: "x")]
        let resolved = MainWindowPin.resolve(
            pin: nil,
            mainApp: nil,
            windows: windows,
            spaceID: 1,
            frontmostPID: 50,
            bundleIDForPID: { _ in "c.x" }
        )
        #expect(resolved.source == .frontmost)
        #expect(resolved.window?.id == 5)
    }

    /// Ghostty oldest (smallest id) but bottom of z-order; TileKit frontmost → top window wins.
    @Test("no usable frontmost → highest z-order window, source zorder (not oldest id)")
    func zorderFallbackWhenFrontmostIsTileKit() {
        let tileKitPID: Int32 = 9_001
        // Discovery order = front→back (CGWindowList). Claude is top; Ghostty oldest id is last.
        let windows = [
            win(id: 400, pid: 40, app: "Claude", title: "chat"),
            win(id: 300, pid: 30, app: "ChatGPT", title: "gpt"),
            win(id: 200, pid: 20, app: "Grok", title: "build"),
            win(id: 100, pid: 10, app: "Ghostty", title: "term"),
        ]
        let resolved = MainWindowPin.resolve(
            pin: nil,
            mainApp: nil,
            windows: windows,
            spaceID: 1,
            frontmostPID: tileKitPID,
            bundleIDForPID: { _ in nil }
        )
        #expect(resolved.source == .zorder)
        #expect(resolved.window?.ownerName == "Claude")
        #expect(resolved.window?.id == 400)
        #expect(resolved.window?.ownerName != "Ghostty")
    }

    @Test("legacy mainApp without pin yields app source")
    func appSource() {
        let windows = [
            win(id: 1, pid: 10, app: "Safari", title: nil),
            win(id: 2, pid: 20, app: "Cursor", title: "a"),
        ]
        let resolved = MainWindowPin.resolve(
            pin: nil,
            mainApp: "Cursor",
            windows: windows,
            spaceID: 1,
            frontmostPID: 10,
            bundleIDForPID: { _ in nil }
        )
        #expect(resolved.source == .app)
        #expect(resolved.window?.id == 2)
    }
}

@Suite("Window target selection")
struct WindowTargetTests {
    private func win(id: UInt32, pid: Int32, app: String, title: String?) -> WindowInfo {
        WindowInfo(
            id: id,
            pid: pid,
            ownerName: app,
            title: title,
            layer: 0,
            isOnscreen: true,
            frame: RectDTO(x: 0, y: 0, width: 10, height: 10),
            spaceIDs: [1],
            onCurrentSpace: true,
            eligibility: .eligible,
            exclusionReason: nil
        )
    }

    @Test("id match")
    func byID() throws {
        let windows = [win(id: 7, pid: 1, app: "A", title: nil)]
        let id = try WindowTarget.resolve(
            .init(id: 7),
            windows: windows,
            frontmostPID: nil,
            bundleIDForPID: { _ in nil }
        )
        #expect(id == 7)
    }

    @Test("app prefers frontmost of that app")
    func appFrontmost() throws {
        let windows = [
            win(id: 1, pid: 10, app: "Ghostty", title: "a"),
            win(id: 2, pid: 11, app: "Ghostty", title: "b"),
        ]
        let id = try WindowTarget.resolve(
            .init(app: "Ghostty"),
            windows: windows,
            frontmostPID: 11,
            bundleIDForPID: { _ in nil }
        )
        #expect(id == 2)
    }

    @Test("strict ambiguous fails")
    func strictAmbiguous() {
        let windows = [
            win(id: 1, pid: 10, app: "Ghostty", title: "a"),
            win(id: 2, pid: 11, app: "Ghostty", title: "b"),
        ]
        #expect(throws: WindowTargetError.ambiguous) {
            try WindowTarget.resolve(
                .init(app: "Ghostty", strict: true),
                windows: windows,
                frontmostPID: nil,
                bundleIDForPID: { _ in nil }
            )
        }
    }

    @Test("not found")
    func notFound() {
        #expect(throws: WindowTargetError.notFound) {
            try WindowTarget.resolve(
                .init(app: "Nope"),
                windows: [win(id: 1, pid: 1, app: "X", title: nil)],
                frontmostPID: nil,
                bundleIDForPID: { _ in nil }
            )
        }
    }
}
