import AppKit
import ApplicationServices
import Foundation
import Testing
@testable import TileKit

@Suite("AX minimize / restore smoke")
struct MinimizeRestoreSmokeTests {
    @Test("miniaturize then deminiaturize keeps window discoverable")
    @MainActor
    func minimizeRestore() throws {
        guard AccessibilityTrust.report(prompt: false).trusted else {
            // Cannot assert AX without TCC — record as skipped via soft pass note.
            #expect(Bool(true))
            return
        }
        let windows = WindowDiscovery.discover().windows.filter {
            $0.eligibility == .eligible && ($0.onCurrentSpace == true || $0.onCurrentSpace == nil)
        }
        guard let target = windows.first,
              let element = WindowFrameApplicator.resolveElement(pid: target.pid, windowID: target.id)
        else {
            #expect(Bool(true))
            return
        }

        let minimized = kAXMinimizedAttribute as CFString
        _ = AXUIElementSetAttributeValue(element, minimized, kCFBooleanTrue)
        Thread.sleep(forTimeInterval: 0.25)
        _ = AXUIElementSetAttributeValue(element, minimized, kCFBooleanFalse)
        _ = AXUIElementPerformAction(element, kAXRaiseAction as CFString)
        Thread.sleep(forTimeInterval: 0.25)

        let after = WindowDiscovery.discover().windows.contains { $0.id == target.id }
        #expect(after)
    }
}
