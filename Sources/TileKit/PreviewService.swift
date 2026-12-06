import Foundation

public enum PreviewService {
    /// Builds a layout preview from live discovery. Never moves or resizes windows.
    @MainActor
    public static func preview(options: PreviewOptions, skyLight: SkyLightBridge = .shared) -> PreviewReport {
        let displays = DisplayDiscovery.discover(skyLight: skyLight)
        let spaces = SpaceDiscovery.discover(skyLight: skyLight)
        let windows = WindowDiscovery.discover(skyLight: skyLight, spaces: spaces)
        let workArea = workAreaCG(from: displays)
        let spaceIDs = SpaceDiscovery.currentSpaceIDs(from: spaces)
        let preference = MainWindowPreference.resolve(
            explicitMainApp: options.mainApp,
            spaceID: spaceIDs.first
        )
        return PreviewPlanner.plan(
            kind: options.kind,
            windows: windows.windows,
            workArea: workArea,
            config: options.layoutConfig,
            spaceCapability: spaces.capability,
            currentSpaceIDs: spaceIDs,
            preference: preference
        )
    }

    /// Pure geometry — safe off the MainActor once `displays` were captured.
    public static func workAreaCG(from displays: [DisplayInfo]) -> LayoutRect {
        let primaryMaxY = displays.map { $0.frame.y + $0.frame.height }.max() ?? 0
        let main = displays.first(where: \.isMain) ?? displays.first
        guard let main else {
            return LayoutRect(x: 0, y: 0, width: 0, height: 0)
        }
        let appKitVisible = LayoutRect(
            x: main.visibleFrame.x,
            y: main.visibleFrame.y,
            width: main.visibleFrame.width,
            height: main.visibleFrame.height
        )
        return CoordinateConversion.cgRect(fromAppKit: appKitVisible, primaryMaxY: primaryMaxY)
    }
}
