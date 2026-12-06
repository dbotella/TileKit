import Foundation

/// HotkeyClash-style panel text scale (macOS has no Dynamic Type for panels).
public enum PanelTextSize {
    public static let defaultsKey = "tilekitPanelTextScale"
    public static let minimum = 1.0
    public static let maximum = 1.5
    public static let step = 0.1

    public static func clamped(_ value: Double) -> Double {
        let stepped = (value / step).rounded() * step
        return min(maximum, max(minimum, (stepped * 10).rounded() / 10))
    }

    public static func increased(from value: Double) -> Double {
        clamped(value + step)
    }

    public static func decreased(from value: Double) -> Double {
        clamped(value - step)
    }
}
