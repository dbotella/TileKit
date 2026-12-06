import Foundation

/// Positions fill-candidate chips around the pointer (Fitts “pixel zero” — idea 3).
public enum PointerChipLayout {
    /// Polar layout: chips on a ring, clockwise from east.
    public static func positions(
        count: Int,
        centerX: Double,
        centerY: Double,
        radius: Double = 72
    ) -> [(x: Double, y: Double)] {
        guard count > 0 else { return [] }
        let n = min(count, 8)
        return (0..<n).map { i in
            let angle = Double(i) * (2 * Double.pi / Double(n))
            return (
                x: centerX + cos(angle) * radius,
                y: centerY + sin(angle) * radius
            )
        }
    }
}
