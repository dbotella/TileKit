import Foundation

/// Detects whether a window frame matches a known Rectangle-style placement.
public enum PlacementGeometryMatch {
    /// Absolute point tolerance relative to the work-area size (also floors at 12 pt).
    public static func match(
        frame: LayoutRect,
        in workArea: LayoutRect,
        relativeTolerance: Double = 0.035
    ) -> PlacementAction? {
        guard workArea.width > 1, workArea.height > 1 else { return nil }
        let tolerance = max(
            12,
            min(workArea.width, workArea.height) * relativeTolerance
        )

        // Prefer exact catalog frames, then half-ratio variants (½ / ⅔ / ⅓).
        var best: (action: PlacementAction, score: Double)?
        for action in PlacementAction.positioningCases {
            guard let snap = action.snapAction else { continue }
            let candidates: [LayoutRect]
            switch snap {
            case .leftHalf, .rightHalf, .topHalf, .bottomHalf:
                candidates = [0.5, 2.0 / 3.0, 1.0 / 3.0].map {
                    RectangleSnap.frame(for: snap, ratio: $0, in: workArea)
                }
            default:
                candidates = [RectangleSnap.frame(for: snap, in: workArea)]
            }
            for expected in candidates {
                let score = maxDelta(frame, expected)
                guard score <= tolerance else { continue }
                if best == nil || score < best!.score {
                    best = (action, score)
                }
            }
        }
        return best?.action
    }

    public static func layoutRect(from dto: RectDTO) -> LayoutRect {
        LayoutRect(x: dto.x, y: dto.y, width: dto.width, height: dto.height)
    }

    private static func maxDelta(_ a: LayoutRect, _ b: LayoutRect) -> Double {
        max(
            abs(a.x - b.x),
            abs(a.y - b.y),
            abs(a.width - b.width),
            abs(a.height - b.height)
        )
    }
}
