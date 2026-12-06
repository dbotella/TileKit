import CoreFoundation
import Foundation

public enum SpaceDiscovery {
    public static func discover(skyLight: SkyLightBridge = .shared) -> SpacesReport {
        guard skyLight.isSpaceDiscoveryAvailable,
              let connection = skyLight.connectionID(),
              let copySpaces = skyLight.copyManagedDisplaySpaces,
              let currentSpace = skyLight.managedDisplayGetCurrentSpace
        else {
            return SpacesReport(
                capability: .unsupported,
                detail: "SkyLight Space symbols unavailable: \(skyLight.missingSymbols.joined(separator: ", "))",
                spaces: []
            )
        }

        guard let spacesCF = copySpaces(connection)?.takeRetainedValue() else {
            return SpacesReport(
                capability: .unsupported,
                detail: "SLSCopyManagedDisplaySpaces returned no data.",
                spaces: []
            )
        }

        let displayEntries = spacesCF as NSArray
        var results: [SpaceInfo] = []
        var missionControlIndex = 1

        for case let displayEntry as NSDictionary in displayEntries {
            let displayUUID = displayEntry["Display Identifier"] as? String
            let displayID = displayUUID.flatMap { skyLight.displayID(forUUIDString: $0) }
            let currentSID: UInt64
            if let displayUUID {
                currentSID = currentSpace(connection, displayUUID as CFString)
            } else {
                currentSID = 0
            }

            let spaces = displayEntry["Spaces"] as? [NSDictionary] ?? []
            for spaceEntry in spaces {
                let sid = (spaceEntry["id64"] as? NSNumber)?.uint64Value ?? 0
                let typeCode = skyLight.spaceGetType?(connection, sid)
                let typeName = spaceTypeName(typeCode)
                let name = skyLight.spaceCopyName?(connection, sid)?.takeRetainedValue() as String?

                results.append(
                    SpaceInfo(
                        id: sid,
                        type: typeName,
                        isCurrent: sid != 0 && sid == currentSID,
                        displayUUID: displayUUID,
                        displayID: displayID,
                        missionControlIndex: missionControlIndex,
                        name: name
                    )
                )
                missionControlIndex += 1
            }
        }

        return SpacesReport(
            capability: .supported,
            detail: nil,
            spaces: results
        )
    }

    public static func currentSpaceIDs(from report: SpacesReport) -> [UInt64] {
        report.spaces.filter(\.isCurrent).map(\.id)
    }

    private static func spaceTypeName(_ code: Int32?) -> String {
        switch code {
        case 0: return "user"
        case 2: return "system"
        case 4: return "fullscreen"
        case nil: return "unknown"
        default: return "other(\(code!))"
        }
    }
}
