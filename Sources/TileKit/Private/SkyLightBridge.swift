import CoreFoundation
import Darwin
import Foundation

/// Runtime-resolved private SkyLight / ColorSync symbols used for Space awareness.
///
/// Symbols are never hard-linked. Missing symbols soft-fail and surface as unsupported.
public final class SkyLightBridge: @unchecked Sendable {
    public static let shared = SkyLightBridge()

    private let skyLightHandle: UnsafeMutableRawPointer?
    private let colorSyncHandle: UnsafeMutableRawPointer?

    public let mainConnectionID: (@convention(c) () -> Int32)?
    public let copyManagedDisplaySpaces: (@convention(c) (Int32) -> Unmanaged<CFArray>?)?
    public let managedDisplayGetCurrentSpace: (@convention(c) (Int32, CFString) -> UInt64)?
    public let spaceGetType: (@convention(c) (Int32, UInt64) -> Int32)?
    public let spaceCopyName: (@convention(c) (Int32, UInt64) -> Unmanaged<CFString>?)?
    public let copyManagedDisplayForSpace: (@convention(c) (Int32, UInt64) -> Unmanaged<CFString>?)?
    public let copySpacesForWindows: (@convention(c) (Int32, Int32, CFArray) -> Unmanaged<CFArray>?)?
    public let displayCreateUUIDFromDisplayID: (@convention(c) (UInt32) -> Unmanaged<CFUUID>?)?
    public let displayGetDisplayIDFromUUID: (@convention(c) (CFUUID) -> UInt32)?

    public let missingSymbols: [String]

    private init() {
        let skyPath = "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight"
        let colorPath = "/System/Library/Frameworks/ColorSync.framework/ColorSync"

        skyLightHandle = dlopen(skyPath, RTLD_LAZY)
        colorSyncHandle = dlopen(colorPath, RTLD_LAZY)

        var missing: [String] = []

        func resolve<T>(_ handle: UnsafeMutableRawPointer?, _ name: String) -> T? {
            guard let handle else {
                missing.append(name)
                return nil
            }
            guard let sym = dlsym(handle, name) else {
                missing.append(name)
                return nil
            }
            return unsafeBitCast(sym, to: T.self)
        }

        mainConnectionID = resolve(skyLightHandle, "SLSMainConnectionID")
        copyManagedDisplaySpaces = resolve(skyLightHandle, "SLSCopyManagedDisplaySpaces")
        managedDisplayGetCurrentSpace = resolve(skyLightHandle, "SLSManagedDisplayGetCurrentSpace")
        spaceGetType = resolve(skyLightHandle, "SLSSpaceGetType")
        spaceCopyName = resolve(skyLightHandle, "SLSSpaceCopyName")
        copyManagedDisplayForSpace = resolve(skyLightHandle, "SLSCopyManagedDisplayForSpace")
        copySpacesForWindows = resolve(skyLightHandle, "SLSCopySpacesForWindows")
        displayCreateUUIDFromDisplayID = resolve(colorSyncHandle, "CGDisplayCreateUUIDFromDisplayID")
        displayGetDisplayIDFromUUID = resolve(colorSyncHandle, "CGDisplayGetDisplayIDFromUUID")

        missingSymbols = missing
    }

    public var isSpaceDiscoveryAvailable: Bool {
        mainConnectionID != nil
            && copyManagedDisplaySpaces != nil
            && managedDisplayGetCurrentSpace != nil
            && displayCreateUUIDFromDisplayID != nil
    }

    public var availability: SkyLightAvailability {
        SkyLightAvailability(
            available: isSpaceDiscoveryAvailable,
            missingSymbols: missingSymbols
        )
    }

    public func connectionID() -> Int32? {
        mainConnectionID?()
    }

    public func uuidString(forDisplayID displayID: UInt32) -> String? {
        guard let create = displayCreateUUIDFromDisplayID,
              let uuid = create(displayID)?.takeRetainedValue() as CFUUID?
        else {
            return nil
        }
        let string = CFUUIDCreateString(nil, uuid) as String
        return string
    }

    public func displayID(forUUIDString uuidString: String) -> UInt32? {
        guard let fromUUID = displayGetDisplayIDFromUUID,
              let uuid = CFUUIDCreateFromString(nil, uuidString as CFString)
        else {
            return nil
        }
        let did = fromUUID(uuid)
        return did == 0 ? nil : did
    }
}
