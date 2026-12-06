import Foundation

/// User-accessible kill switch for all TileKit input interception (0.16).
public enum InputInterceptionSettings {
    public static let suspendedDefaultsKey = "inputInterceptionSuspended"

    public static var isSuspended: Bool {
        UserDefaults.standard.bool(forKey: suspendedDefaultsKey)
    }

    public static func setSuspended(_ value: Bool) {
        UserDefaults.standard.set(value, forKey: suspendedDefaultsKey)
    }
}
