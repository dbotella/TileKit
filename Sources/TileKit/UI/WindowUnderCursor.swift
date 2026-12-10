import CoreGraphics
import Foundation

/// CGWindowList hit-test — no Accessibility. Safe off the main thread.
public enum WindowUnderCursor {
    public struct Match: Equatable, Sendable {
        public var id: UInt32
        public var pid: Int32
        public var ownerName: String
        public var appKitFrame: LayoutRect

        public init(id: UInt32, pid: Int32, ownerName: String, appKitFrame: LayoutRect) {
            self.id = id
            self.pid = pid
            self.ownerName = ownerName
            self.appKitFrame = appKitFrame
        }
    }

    /// Topmost on-screen window under an AppKit point (CG list order = front to back).
    public static func resolve(
        appKitX: Double,
        appKitY: Double,
        primaryMaxY: Double,
        excludingPID: Int32
    ) -> Match? {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let infoList = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return nil
        }
        let cgY = primaryMaxY - appKitY
        for entry in infoList {
            guard let windowID = entry[kCGWindowNumber as String] as? UInt32
                ?? (entry[kCGWindowNumber as String] as? NSNumber)?.uint32Value
            else { continue }
            let pid = (entry[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value ?? 0
            if pid == excludingPID { continue }
            let layer = (entry[kCGWindowLayer as String] as? NSNumber)?.intValue ?? -1
            if layer != 0 { continue }
            let owner = entry[kCGWindowOwnerName as String] as? String ?? ""
            if IgnoredAppsStore.ignoredOwnerNames().contains(owner) { continue }
            let bounds = entry[kCGWindowBounds as String] as? [String: Any] ?? [:]
            let fx = (bounds["X"] as? NSNumber)?.doubleValue ?? 0
            let fy = (bounds["Y"] as? NSNumber)?.doubleValue ?? 0
            let fw = (bounds["Width"] as? NSNumber)?.doubleValue ?? 0
            let fh = (bounds["Height"] as? NSNumber)?.doubleValue ?? 0
            guard fw >= 50, fh >= 50 else { continue }
            guard appKitX >= fx, appKitX <= fx + fw, cgY >= fy, cgY <= fy + fh else { continue }
            let appKit = CoordinateConversion.appKitRect(
                fromCG: LayoutRect(x: fx, y: fy, width: fw, height: fh),
                primaryMaxY: primaryMaxY
            )
            return Match(id: windowID, pid: pid, ownerName: owner, appKitFrame: appKit)
        }
        return nil
    }

    public static func appKitFrame(windowID: UInt32, primaryMaxY: Double) -> LayoutRect? {
        let options: CGWindowListOption = [.optionIncludingWindow]
        guard let infoList = CGWindowListCopyWindowInfo(options, windowID) as? [[String: Any]],
              let entry = infoList.first
        else { return nil }
        let bounds = entry[kCGWindowBounds as String] as? [String: Any] ?? [:]
        let fx = (bounds["X"] as? NSNumber)?.doubleValue ?? 0
        let fy = (bounds["Y"] as? NSNumber)?.doubleValue ?? 0
        let fw = (bounds["Width"] as? NSNumber)?.doubleValue ?? 0
        let fh = (bounds["Height"] as? NSNumber)?.doubleValue ?? 0
        guard fw > 0, fh > 0 else { return nil }
        return CoordinateConversion.appKitRect(
            fromCG: LayoutRect(x: fx, y: fy, width: fw, height: fh),
            primaryMaxY: primaryMaxY
        )
    }
}
