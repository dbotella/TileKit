import Foundation

public enum WindowClassifier {
    public static let excludedOwnerNames: Set<String> = [
        "Dock",
        "Window Server",
        "Control Center",
        "Notification Center",
        "SystemUIServer",
        "Wallpaper",
        "Spotlight",
        "TextInputMenuAgent",
        "UIKitSystem",
        "loginwindow",
        "ScreenSaverEngine",
        // Never tile our own menu-bar / selector chrome.
        "TileKit",
        "tilekitd",
    ]

    public static func classify(
        ownerName: String,
        layer: Int,
        isOnscreen: Bool,
        frame: RectDTO,
        onCurrentSpace: Bool?,
        ignoredOwnerNames: Set<String> = []
    ) -> (WindowEligibility, String?) {
        if !isOnscreen {
            return (.excluded, "not-onscreen")
        }
        if layer != 0 {
            return (.excluded, "non-zero-layer")
        }
        if frame.width < 1 || frame.height < 1 {
            return (.excluded, "empty-bounds")
        }
        // Panels / title-strip chrome are not tileable content windows.
        if frame.height < 80 || frame.width < 80 {
            return (.excluded, "too-small")
        }
        if excludedOwnerNames.contains(ownerName) {
            return (.excluded, "system-owner")
        }
        if ignoredOwnerNames.contains(ownerName) {
            return (.excluded, "user-ignored")
        }
        if onCurrentSpace == false {
            return (.excluded, "other-space")
        }
        return (.eligible, nil)
    }
}
