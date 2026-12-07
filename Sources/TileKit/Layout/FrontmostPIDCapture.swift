import AppKit
import Foundation

/// Captures / ranks frontmost PIDs for main-window resolution without treating TileKit as a candidate.
public enum FrontmostPIDCapture {
    public static let tileKitBundleIDPrefixes: [String] = [
        "local.tilekit",
    ]

    public static func isTileKitBundleID(_ bundleID: String?) -> Bool {
        guard let bundleID, !bundleID.isEmpty else { return false }
        return tileKitBundleIDPrefixes.contains { bundleID == $0 || bundleID.hasPrefix($0 + ".") }
    }

    public static func isTileKitPID(_ pid: Int32) -> Bool {
        guard let app = NSRunningApplication(processIdentifier: pid) else { return false }
        return isTileKitBundleID(app.bundleIdentifier)
    }

    /// Prefer an explicit PID (from UI / IPC), else live frontmost, but never TileKit itself.
    public static func usable(explicit: Int32? = nil) -> Int32? {
        if let explicit, !isTileKitPID(explicit) {
            return explicit
        }
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        if isTileKitBundleID(app.bundleIdentifier) {
            return nil
        }
        return app.processIdentifier
    }

    /// Dynamic reconcile: frozen session intention wins over live focus.
    public static func forReconcile(session: Int32?, live: Int32?) -> Int32? {
        if let session, !isTileKitPID(session) {
            return session
        }
        if let live, !isTileKitPID(live) {
            return live
        }
        return nil
    }
}
