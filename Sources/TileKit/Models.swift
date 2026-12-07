import Foundation

public struct RectDTO: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

public struct DisplayInfo: Codable, Equatable, Sendable {
    public var id: UInt32
    public var uuid: String?
    public var name: String
    public var frame: RectDTO
    public var visibleFrame: RectDTO
    public var isMain: Bool
    public var backingScaleFactor: Double

    public init(
        id: UInt32,
        uuid: String?,
        name: String,
        frame: RectDTO,
        visibleFrame: RectDTO,
        isMain: Bool,
        backingScaleFactor: Double
    ) {
        self.id = id
        self.uuid = uuid
        self.name = name
        self.frame = frame
        self.visibleFrame = visibleFrame
        self.isMain = isMain
        self.backingScaleFactor = backingScaleFactor
    }
}

public enum SpaceCapability: String, Codable, Sendable {
    case supported
    case unsupported
}

public struct SpaceInfo: Codable, Equatable, Sendable {
    public var id: UInt64
    public var type: String
    public var isCurrent: Bool
    public var displayUUID: String?
    public var displayID: UInt32?
    public var missionControlIndex: Int?
    public var name: String?

    public init(
        id: UInt64,
        type: String,
        isCurrent: Bool,
        displayUUID: String?,
        displayID: UInt32?,
        missionControlIndex: Int?,
        name: String?
    ) {
        self.id = id
        self.type = type
        self.isCurrent = isCurrent
        self.displayUUID = displayUUID
        self.displayID = displayID
        self.missionControlIndex = missionControlIndex
        self.name = name
    }
}

public struct SpacesReport: Codable, Equatable, Sendable {
    public var capability: SpaceCapability
    public var detail: String?
    public var spaces: [SpaceInfo]

    public init(capability: SpaceCapability, detail: String?, spaces: [SpaceInfo]) {
        self.capability = capability
        self.detail = detail
        self.spaces = spaces
    }
}

public enum WindowEligibility: String, Codable, Sendable {
    case eligible
    case excluded
}

public struct WindowInfo: Codable, Equatable, Sendable {
    public var id: UInt32
    public var pid: Int32
    public var ownerName: String
    public var title: String?
    public var layer: Int
    public var isOnscreen: Bool
    public var frame: RectDTO
    public var spaceIDs: [UInt64]?
    public var onCurrentSpace: Bool?
    public var eligibility: WindowEligibility
    public var exclusionReason: String?

    public init(
        id: UInt32,
        pid: Int32,
        ownerName: String,
        title: String?,
        layer: Int,
        isOnscreen: Bool,
        frame: RectDTO,
        spaceIDs: [UInt64]?,
        onCurrentSpace: Bool?,
        eligibility: WindowEligibility,
        exclusionReason: String?
    ) {
        self.id = id
        self.pid = pid
        self.ownerName = ownerName
        self.title = title
        self.layer = layer
        self.isOnscreen = isOnscreen
        self.frame = frame
        self.spaceIDs = spaceIDs
        self.onCurrentSpace = onCurrentSpace
        self.eligibility = eligibility
        self.exclusionReason = exclusionReason
    }
}

public struct WindowsReport: Codable, Equatable, Sendable {
    public var spaceCapability: SpaceCapability
    public var spaceDetail: String?
    public var currentSpaceIDs: [UInt64]
    public var windows: [WindowInfo]

    public init(
        spaceCapability: SpaceCapability,
        spaceDetail: String?,
        currentSpaceIDs: [UInt64],
        windows: [WindowInfo]
    ) {
        self.spaceCapability = spaceCapability
        self.spaceDetail = spaceDetail
        self.currentSpaceIDs = currentSpaceIDs
        self.windows = windows
    }
}

public struct AccessibilityReport: Codable, Equatable, Sendable {
    public var trusted: Bool
    public var detail: String

    public init(trusted: Bool, detail: String) {
        self.trusted = trusted
        self.detail = detail
    }
}

public struct WindowManagerInfo: Codable, Equatable, Sendable {
    public var name: String
    public var bundleIdentifier: String?
    public var running: Bool
    public var detail: String?

    public init(name: String, bundleIdentifier: String?, running: Bool, detail: String?) {
        self.name = name
        self.bundleIdentifier = bundleIdentifier
        self.running = running
        self.detail = detail
    }
}

public struct DoctorReport: Codable, Equatable, Sendable {
    public var version: String
    public var macOSVersion: String
    public var accessibility: AccessibilityReport
    public var skyLight: SkyLightAvailability
    public var displays: [DisplayInfo]
    public var spaces: SpacesReport
    public var windowManagers: [WindowManagerInfo]
    /// Secure Event Input (password fields, Ghostty « Secure Keyboard Entry »).
    public var secureKeyboardEntry: Bool

    public init(
        version: String,
        macOSVersion: String,
        accessibility: AccessibilityReport,
        skyLight: SkyLightAvailability,
        displays: [DisplayInfo],
        spaces: SpacesReport,
        windowManagers: [WindowManagerInfo],
        secureKeyboardEntry: Bool = false
    ) {
        self.version = version
        self.macOSVersion = macOSVersion
        self.accessibility = accessibility
        self.skyLight = skyLight
        self.displays = displays
        self.spaces = spaces
        self.windowManagers = windowManagers
        self.secureKeyboardEntry = secureKeyboardEntry
    }
}

public struct SkyLightAvailability: Codable, Equatable, Sendable {
    public var available: Bool
    public var missingSymbols: [String]

    public init(available: Bool, missingSymbols: [String]) {
        self.available = available
        self.missingSymbols = missingSymbols
    }
}

public struct StatusReport: Codable, Equatable, Sendable {
    public var version: String
    public var accessibilityTrusted: Bool
    public var skyLightAvailable: Bool
    public var displayCount: Int
    public var currentSpaceIDs: [UInt64]
    public var spaceCapability: SpaceCapability
    public var eligibleWindowCount: Int
    public var excludedWindowCount: Int
    public var runningWindowManagers: [String]

    public init(
        version: String,
        accessibilityTrusted: Bool,
        skyLightAvailable: Bool,
        displayCount: Int,
        currentSpaceIDs: [UInt64],
        spaceCapability: SpaceCapability,
        eligibleWindowCount: Int,
        excludedWindowCount: Int,
        runningWindowManagers: [String]
    ) {
        self.version = version
        self.accessibilityTrusted = accessibilityTrusted
        self.skyLightAvailable = skyLightAvailable
        self.displayCount = displayCount
        self.currentSpaceIDs = currentSpaceIDs
        self.spaceCapability = spaceCapability
        self.eligibleWindowCount = eligibleWindowCount
        self.excludedWindowCount = excludedWindowCount
        self.runningWindowManagers = runningWindowManagers
    }
}

public struct VersionReport: Codable, Equatable, Sendable {
    public var name: String
    public var version: String

    public init(name: String = "tilectl", version: String = TileKitVersion.string) {
        self.name = name
        self.version = version
    }
}
