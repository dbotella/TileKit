import Foundation

/// Global on/off for TileKit automation (wheels, Carbon snaps, green button).
/// Menu and Settings stay reachable while disabled (LockIME / KeyMapPlus pattern).
public enum MasterEnableSettings {
    public static let defaultsKey = "tilekit.masterEnabled"

    public static func isEnabled(defaults: UserDefaults = .standard) -> Bool {
        if defaults.object(forKey: defaultsKey) == nil { return true }
        return defaults.bool(forKey: defaultsKey)
    }

    public static func setEnabled(_ enabled: Bool, defaults: UserDefaults = .standard) {
        defaults.set(enabled, forKey: defaultsKey)
    }
}

/// Whether the menu-bar accessory icon is shown (`MenuBarExtra(isInserted:)`).
public enum MenuBarVisibilitySettings {
    public static let defaultsKey = "tilekit.menuBarIconVisible"

    public static func isVisible(defaults: UserDefaults = .standard) -> Bool {
        if defaults.object(forKey: defaultsKey) == nil { return true }
        return defaults.bool(forKey: defaultsKey)
    }

    public static func setVisible(_ visible: Bool, defaults: UserDefaults = .standard) {
        defaults.set(visible, forKey: defaultsKey)
    }
}
