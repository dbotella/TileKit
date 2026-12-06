import Foundation
import TileKit

/// Shared grid metrics so the selector view and keyboard focus stay in sync.
enum SelectorLayoutMetrics {
    static let gridColumnCount = 5
    static let panelWidth: CGFloat = 560
    static let panelMaxHeight: CGFloat = 920
    static let panelHeightRatio: CGFloat = 0.85

    /// Stable category → layouts (all 20, never filtered by Suggested).
    static func layouts(in category: LayoutCategory) -> [LayoutKind] {
        LayoutKind.allCases.filter { $0.category == category }
    }

    /// Grid cells in visual order: category blocks, each laid out in `gridColumnCount` columns.
    static func gridCells() -> [FocusCell] {
        var cells: [FocusCell] = []
        var rowBase = 0
        for category in LayoutCategory.allCases {
            let items = layouts(in: category)
            guard !items.isEmpty else { continue }
            for (index, kind) in items.enumerated() {
                cells.append(
                    FocusCell(
                        kind: kind,
                        row: rowBase + index / gridColumnCount,
                        column: index % gridColumnCount
                    )
                )
            }
            let rowsUsed = (items.count + gridColumnCount - 1) / gridColumnCount
            rowBase += rowsUsed
        }
        return cells
    }

    struct FocusCell: Equatable, Sendable {
        var kind: LayoutKind
        var row: Int
        var column: Int
    }
}
