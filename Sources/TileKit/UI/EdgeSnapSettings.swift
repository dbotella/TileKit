import Foundation

/// Drag-window-to-edge snap (Windows / Rectangle style).
public enum EdgeSnapSettings {
    public static let defaultsKey = "edgeSnapEnabled.v1"
    /// Legacy corner-dwell that opened the paving wheel — off when edge snap is on.
    public static let cornerDwellDefaultsKey = "cornerDragDwellEnabled.v1"

    public static func isEnabled(defaults: UserDefaults = .standard) -> Bool {
        if defaults.object(forKey: defaultsKey) == nil {
            return true
        }
        return defaults.bool(forKey: defaultsKey)
    }

    public static func setEnabled(_ enabled: Bool, defaults: UserDefaults = .standard) {
        defaults.set(enabled, forKey: defaultsKey)
    }

    /// Corner + 0.35 s → paving wheel. Default **off** (mode conflict with edge snap).
    public static func isCornerDwellEnabled(defaults: UserDefaults = .standard) -> Bool {
        if defaults.object(forKey: cornerDwellDefaultsKey) == nil {
            return false
        }
        return defaults.bool(forKey: cornerDwellDefaultsKey)
    }

    public static func setCornerDwellEnabled(_ enabled: Bool, defaults: UserDefaults = .standard) {
        defaults.set(enabled, forKey: cornerDwellDefaultsKey)
    }
}
