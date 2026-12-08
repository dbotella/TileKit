import Foundation
import TileKit

/// Shared grid metrics so the selector view and keyboard focus stay in sync.
enum SelectorLayoutMetrics {
    static let gridColumnCount = 5
    static let panelWidth: CGFloat = 560
    static let panelMaxHeight: CGFloat = 920
    static let panelHeightRatio: CGFloat = 0.85

    /// Category → layouts for the selector. Main stack puts the preferred edge first.
    static func layouts(in category: LayoutCategory, preferredEdge: LayoutEdge = .left) -> [LayoutKind] {
        switch category {
        case .main:
            return MainSideCatalog.selectorMainStackKinds(edge: preferredEdge)
        case .split:
            return [.columns, .rows, .thirds]
        case .grid:
            return [.grid, .quarters]
        case .topology, .focus, .free:
            return LayoutKind.allCases.filter {
                $0.category == category && $0.appearsInSelectorCatalog
            }
        }
    }

    /// Grid cells in visual order: category blocks, each laid out in `gridColumnCount` columns.
    static func gridCells(preferredEdge: LayoutEdge = .left) -> [FocusCell] {
        var cells: [FocusCell] = []
        var rowBase = 0
        for category in LayoutCategory.allCases {
            let items = layouts(in: category, preferredEdge: preferredEdge)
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
