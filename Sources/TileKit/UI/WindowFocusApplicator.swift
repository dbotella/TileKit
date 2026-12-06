import AppKit
import ApplicationServices
import Foundation

/// Raise a window to the front (AX raise + activate app).
public enum WindowFocusApplicator {
    @discardableResult
    public static func raise(windowID: UInt32, pid: pid_t) -> Bool {
        var raised = false
        if let element = WindowFrameApplicator.resolveElement(pid: pid, windowID: windowID) {
            let status = AXUIElementPerformAction(element, kAXRaiseAction as CFString)
            raised = status == .success
        }
        if let app = NSRunningApplication(processIdentifier: pid) {
            raised = app.activate() || raised
        }
        return raised
    }
}
