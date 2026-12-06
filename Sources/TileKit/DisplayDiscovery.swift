import AppKit
import CoreGraphics
import Foundation

public enum DisplayDiscovery {
    @MainActor
    public static func discover(skyLight: SkyLightBridge = .shared) -> [DisplayInfo] {
        let screens = NSScreen.screens
        let mainID = screens.first.flatMap(displayID(of:))

        return screens.compactMap { screen in
            guard let id = displayID(of: screen) else { return nil }
            let frame = screen.frame
            let visible = screen.visibleFrame
            return DisplayInfo(
                id: id,
                uuid: skyLight.uuidString(forDisplayID: id),
                name: screen.localizedName,
                frame: RectDTO(
                    x: frame.origin.x,
                    y: frame.origin.y,
                    width: frame.size.width,
                    height: frame.size.height
                ),
                visibleFrame: RectDTO(
                    x: visible.origin.x,
                    y: visible.origin.y,
                    width: visible.size.width,
                    height: visible.size.height
                ),
                isMain: id == mainID,
                backingScaleFactor: Double(screen.backingScaleFactor)
            )
        }
    }

    @MainActor
    private static func displayID(of screen: NSScreen) -> UInt32? {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        guard let number = screen.deviceDescription[key] as? NSNumber else {
            return nil
        }
        return number.uint32Value
    }
}
