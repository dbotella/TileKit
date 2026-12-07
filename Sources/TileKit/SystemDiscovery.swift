import Foundation

public enum SystemDiscovery {
    @MainActor
    public static func doctor(skyLight: SkyLightBridge = .shared) -> DoctorReport {
        let displays = DisplayDiscovery.discover(skyLight: skyLight)
        let spaces = SpaceDiscovery.discover(skyLight: skyLight)
        return DoctorReport(
            version: TileKitVersion.string,
            macOSVersion: ProcessInfo.processInfo.operatingSystemVersionString,
            accessibility: AccessibilityTrust.report(prompt: false),
            skyLight: skyLight.availability,
            displays: displays,
            spaces: spaces,
            windowManagers: WindowManagerProbe.detect(),
            secureKeyboardEntry: SecureInputProbe.isEnabled()
        )
    }

    @MainActor
    public static func status(skyLight: SkyLightBridge = .shared) -> StatusReport {
        let doctor = doctor(skyLight: skyLight)
        let windows = WindowDiscovery.discover(skyLight: skyLight, spaces: doctor.spaces)
        let eligible = windows.windows.filter { $0.eligibility == .eligible }.count
        let excluded = windows.windows.filter { $0.eligibility == .excluded }.count
        return StatusReport(
            version: TileKitVersion.string,
            accessibilityTrusted: doctor.accessibility.trusted,
            skyLightAvailable: doctor.skyLight.available,
            displayCount: doctor.displays.count,
            currentSpaceIDs: SpaceDiscovery.currentSpaceIDs(from: doctor.spaces),
            spaceCapability: doctor.spaces.capability,
            eligibleWindowCount: eligible,
            excludedWindowCount: excluded,
            runningWindowManagers: doctor.windowManagers.filter(\.running).map(\.name)
        )
    }
}
