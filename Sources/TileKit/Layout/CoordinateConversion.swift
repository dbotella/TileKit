import Foundation

/// AppKit ↔ CoreGraphics global coordinate conversion.
/// Matches Rectangle's `CGRect.screenFlipped` approach: flip against primary `frame.maxY`.
public enum CoordinateConversion {
    public static func cgRect(fromAppKit rect: LayoutRect, primaryMaxY: Double) -> LayoutRect {
        LayoutRect(
            x: rect.x,
            y: primaryMaxY - rect.maxY,
            width: rect.width,
            height: rect.height
        )
    }

    public static func appKitRect(fromCG rect: LayoutRect, primaryMaxY: Double) -> LayoutRect {
        LayoutRect(
            x: rect.x,
            y: primaryMaxY - rect.maxY,
            width: rect.width,
            height: rect.height
        )
    }
}
