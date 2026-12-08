import CoreGraphics
import Foundation

public enum WindowDiscovery {
    public static func discover(
        skyLight: SkyLightBridge = .shared,
        spaces: SpacesReport? = nil
    ) -> WindowsReport {
        let spacesReport = spaces ?? SpaceDiscovery.discover(skyLight: skyLight)
        let currentIDs = Set(SpaceDiscovery.currentSpaceIDs(from: spacesReport))
        let spaceCapability = spacesReport.capability
        let spaceDetail = spacesReport.detail

        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let infoList = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return WindowsReport(
                spaceCapability: spaceCapability,
                spaceDetail: spaceDetail,
                currentSpaceIDs: Array(currentIDs).sorted(),
                windows: []
            )
        }

        let canResolveSpaces =
            spaceCapability == .supported
            && skyLight.copySpacesForWindows != nil
            && skyLight.connectionID() != nil

        var windows: [WindowInfo] = []
        for entry in infoList {
            guard let windowID = entry[kCGWindowNumber as String] as? UInt32
                    ?? (entry[kCGWindowNumber as String] as? NSNumber)?.uint32Value
            else {
                continue
            }

            let pid = (entry[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value ?? 0
            let owner = entry[kCGWindowOwnerName as String] as? String ?? ""
            let title = entry[kCGWindowName as String] as? String
            let layer = (entry[kCGWindowLayer as String] as? NSNumber)?.intValue ?? -1
            let isOnscreen = (entry[kCGWindowIsOnscreen as String] as? NSNumber)?.boolValue ?? true
            let bounds = entry[kCGWindowBounds as String] as? [String: Any] ?? [:]
            let frame = RectDTO(
                x: (bounds["X"] as? NSNumber)?.doubleValue ?? 0,
                y: (bounds["Y"] as? NSNumber)?.doubleValue ?? 0,
                width: (bounds["Width"] as? NSNumber)?.doubleValue ?? 0,
                height: (bounds["Height"] as? NSNumber)?.doubleValue ?? 0
            )

            var spaceIDs: [UInt64]?
            var onCurrent: Bool?
            if canResolveSpaces, let resolved = spacesForWindow(windowID, skyLight: skyLight) {
                spaceIDs = resolved
                onCurrent = resolved.contains { currentIDs.contains($0) }
            }

            let (eligibility, reason) = WindowClassifier.classify(
                ownerName: owner,
                layer: layer,
                isOnscreen: isOnscreen,
                frame: frame,
                onCurrentSpace: onCurrent,
                ignoredOwnerNames: IgnoredAppsStore.ignoredOwnerNames()
            )

            windows.append(
                WindowInfo(
                    id: windowID,
                    pid: pid,
                    ownerName: owner,
                    title: title,
                    layer: layer,
                    isOnscreen: isOnscreen,
                    frame: frame,
                    spaceIDs: spaceIDs,
                    onCurrentSpace: onCurrent,
                    eligibility: eligibility,
                    exclusionReason: reason
                )
            )
        }

        // Prefer current-space windows when membership is known; still report others as excluded.
        if spaceCapability == .supported {
            windows.sort { lhs, rhs in
                let l = lhs.onCurrentSpace == true
                let r = rhs.onCurrentSpace == true
                if l != r { return l && !r }
                return lhs.id < rhs.id
            }
        } else {
            windows.sort { $0.id < $1.id }
        }

        return WindowsReport(
            spaceCapability: spaceCapability,
            spaceDetail: spaceDetail,
            currentSpaceIDs: Array(currentIDs).sorted(),
            windows: windows
        )
    }

    private static func spacesForWindow(_ windowID: UInt32, skyLight: SkyLightBridge) -> [UInt64]? {
        guard let connection = skyLight.connectionID(),
              let copySpaces = skyLight.copySpacesForWindows
        else {
            return nil
        }

        let number = NSNumber(value: windowID)
        let windowList = [number] as CFArray
        // selector 0x7 matches yabai's window_space() query.
        guard let spacesRef = copySpaces(connection, 0x7, windowList)?.takeRetainedValue() as CFArray? else {
            return nil
        }

        let count = CFArrayGetCount(spacesRef)
        var result: [UInt64] = []
        result.reserveCapacity(count)
        for index in 0..<count {
            let value = unsafeBitCast(CFArrayGetValueAtIndex(spacesRef, index), to: AnyObject.self)
            if let number = value as? NSNumber {
                result.append(number.uint64Value)
            }
        }
        return result
    }
}
