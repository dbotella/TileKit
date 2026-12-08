import Foundation

/// Pure geometry layout engine — no AppKit / Accessibility imports.
///
/// **Primary tiling model:** BSP (`BSPSession`) mirrors yabai's persistent
/// per-Space topology (insert / remove / balance). Other kinds are interchangeable
/// algorithms registered in `LayoutRegistry`.
public enum LayoutEngine {
    public static func compute(
        kind: LayoutKind,
        workArea: LayoutRect,
        windows: [LayoutWindow],
        config: LayoutConfig
    ) -> LayoutPlan {
        compute(
            intent: LayoutIntent.from(kind: kind, config: config),
            workArea: workArea,
            windows: windows,
            config: config,
            planKind: kind
        )
    }

    public static func compute(
        intent: LayoutIntent,
        workArea: LayoutRect,
        windows: [LayoutWindow],
        config: LayoutConfig,
        planKind: LayoutKind? = nil
    ) -> LayoutPlan {
        let kind = planKind ?? intent.resolveAlias(config: config)
        let ordered = windows.sorted {
            if $0.orderKey != $1.orderKey { return $0.orderKey < $1.orderKey }
            return $0.id < $1.id
        }
        let orderedIDs = ordered.map(\.id)

        if intent.structure == .free {
            return LayoutPlan(kind: kind, frames: [:], unmatched: [], orderedIDs: orderedIDs)
        }

        guard !ordered.isEmpty else {
            return LayoutPlan(kind: kind, frames: [:], unmatched: [], orderedIDs: [])
        }

        let usable = workArea.inset(by: config.padding)
        guard usable.width > 0, usable.height > 0 else {
            return LayoutPlan(kind: kind, frames: [:], unmatched: orderedIDs, orderedIDs: orderedIDs)
        }

        let ratio = intent.resolvedRatio(config: config)
        let rects: [LayoutRect]
        switch intent.structure {
        case .bsp:
            let session = BSPSession(
                workArea: usable,
                gap: config.gap,
                splitRatio: ratio,
                autoBalance: true
            )
            for window in ordered {
                session.insert(window.id)
            }
            let frameMap = session.frames()
            rects = ordered.map { frameMap[$0.id] ?? LayoutRect(x: 0, y: 0, width: 0, height: 0) }
        case .equal:
            if let columns = intent.columns, columns > 0 {
                rects = fixedColumns(in: usable, columnCount: columns, count: ordered.count, gap: config.gap)
            } else if intent.axis == .vertical {
                rects = rows(in: usable, count: ordered.count, gap: config.gap)
            } else {
                rects = columns(in: usable, count: ordered.count, gap: config.gap)
            }
        case .grid:
            if let columns = intent.columns, columns > 0 {
                rects = fixedColumns(
                    in: usable,
                    columnCount: columns,
                    count: ordered.count,
                    gap: config.gap,
                    fill: intent.columnFill ?? .leading
                )
            } else {
                rects = grid(in: usable, count: ordered.count, gap: config.gap)
            }
        case .main:
            let edge = intent.edge ?? .left
            rects = mainPane(
                in: usable,
                count: ordered.count,
                gap: config.gap,
                ratio: ratio,
                primary: primaryEdge(edge)
            )
        case .center:
            rects = centerMain(in: usable, count: ordered.count, gap: config.gap, ratio: ratio)
        case .focus:
            if intent.focusMode == .monocle {
                rects = [usable] + Array(
                    repeating: LayoutRect(x: usable.x, y: usable.y, width: 0, height: 0),
                    count: max(0, ordered.count - 1)
                )
            } else {
                rects = Array(repeating: usable, count: ordered.count)
            }
        case .free:
            rects = []
        }

        let isMonocle = intent.structure == .focus && intent.focusMode == .monocle
        var frames: [UInt32: LayoutRect] = [:]
        var unmatched: [UInt32] = []

        for (window, rect) in zip(ordered, rects) {
            if isMonocle && window.id != ordered[0].id {
                continue
            }
            if rect.width + 0.001 < window.minSize.width || rect.height + 0.001 < window.minSize.height {
                unmatched.append(window.id)
            } else if rect.width > 0, rect.height > 0 {
                frames[window.id] = rect
            }
        }

        if !unmatched.isEmpty {
            return LayoutPlan(kind: kind, frames: [:], unmatched: orderedIDs, orderedIDs: orderedIDs)
        }

        return LayoutPlan(kind: kind, frames: frames, unmatched: unmatched, orderedIDs: orderedIDs)
    }

    private static func primaryEdge(_ edge: LayoutEdge) -> PrimaryEdge {
        switch edge {
        case .left: return .left
        case .right: return .right
        case .top: return .top
        case .bottom: return .bottom
        }
    }

    public static var supportedKinds: [LayoutKind] { LayoutKind.allCases }

    // MARK: - Stateless algorithms

    private static func columns(in area: LayoutRect, count: Int, gap: Double) -> [LayoutRect] {
        let widths = LayoutSplit.lengths(total: area.width, count: count, gap: gap)
        return LayoutSplit.placeHorizontally(in: area, widths: widths, gap: gap)
    }

    private static func rows(in area: LayoutRect, count: Int, gap: Double) -> [LayoutRect] {
        let heights = LayoutSplit.lengths(total: area.height, count: count, gap: gap)
        return LayoutSplit.placeVertically(in: area, heights: heights, gap: gap)
    }

    private static func grid(in area: LayoutRect, count: Int, gap: Double) -> [LayoutRect] {
        let columnCount = Int(ceil(sqrt(Double(count))))
        let rowCount = Int(ceil(Double(count) / Double(columnCount)))
        let widths = LayoutSplit.lengths(total: area.width, count: columnCount, gap: gap)
        let heights = LayoutSplit.lengths(total: area.height, count: rowCount, gap: gap)

        var frames: [LayoutRect] = []
        frames.reserveCapacity(count)
        for index in 0..<count {
            let column = index % columnCount
            let row = index / columnCount
            let x = area.x + widths.prefix(column).reduce(0, +) + gap * Double(column)
            let y = area.y + heights.prefix(row).reduce(0, +) + gap * Double(row)
            frames.append(LayoutRect(x: x, y: y, width: widths[column], height: heights[row]))
        }
        return frames
    }

    private enum PrimaryEdge {
        case left, right, top, bottom
    }

    private static func mainPane(
        in area: LayoutRect,
        count: Int,
        gap: Double,
        ratio: Double,
        primary: PrimaryEdge
    ) -> [LayoutRect] {
        if count == 1 { return [area] }

        switch primary {
        case .left, .right:
            let primaryWidth = area.width * ratio
            let stackWidth = max(0, area.width - primaryWidth - gap)
            let primaryRect: LayoutRect
            let stackArea: LayoutRect
            if primary == .left {
                primaryRect = LayoutRect(x: area.x, y: area.y, width: primaryWidth, height: area.height)
                stackArea = LayoutRect(x: area.x + primaryWidth + gap, y: area.y, width: stackWidth, height: area.height)
            } else {
                stackArea = LayoutRect(x: area.x, y: area.y, width: stackWidth, height: area.height)
                primaryRect = LayoutRect(x: area.x + stackWidth + gap, y: area.y, width: primaryWidth, height: area.height)
            }
            return [primaryRect] + rows(in: stackArea, count: count - 1, gap: gap)
        case .top:
            let primaryHeight = area.height * ratio
            let stackHeight = max(0, area.height - primaryHeight - gap)
            let primaryRect = LayoutRect(x: area.x, y: area.y, width: area.width, height: primaryHeight)
            let stackArea = LayoutRect(x: area.x, y: area.y + primaryHeight + gap, width: area.width, height: stackHeight)
            return [primaryRect] + columns(in: stackArea, count: count - 1, gap: gap)
        case .bottom:
            let primaryHeight = area.height * ratio
            let stackHeight = max(0, area.height - primaryHeight - gap)
            let stackArea = LayoutRect(x: area.x, y: area.y, width: area.width, height: stackHeight)
            let primaryRect = LayoutRect(
                x: area.x,
                y: area.y + stackHeight + gap,
                width: area.width,
                height: primaryHeight
            )
            return [primaryRect] + columns(in: stackArea, count: count - 1, gap: gap)
        }
    }

    private static func centerMain(in area: LayoutRect, count: Int, gap: Double, ratio: Double) -> [LayoutRect] {
        if count == 1 { return [area] }
        if count == 2 {
            return columns(in: area, count: 2, gap: gap)
        }

        let centerWidth = area.width * ratio
        let sideTotal = max(0, area.width - centerWidth - gap * 2)
        let leftWidth = sideTotal / 2
        let rightWidth = sideTotal - leftWidth
        let leftArea = LayoutRect(x: area.x, y: area.y, width: leftWidth, height: area.height)
        let center = LayoutRect(x: area.x + leftWidth + gap, y: area.y, width: centerWidth, height: area.height)
        let rightArea = LayoutRect(x: center.maxX + gap, y: area.y, width: rightWidth, height: area.height)

        let sideCount = count - 1
        let leftCount = sideCount / 2
        let rightCount = sideCount - leftCount
        let leftRects = leftCount > 0 ? rows(in: leftArea, count: leftCount, gap: gap) : []
        let rightRects = rightCount > 0 ? rows(in: rightArea, count: rightCount, gap: gap) : []
        return [center] + leftRects + rightRects
    }

    /// Pack `count` windows into a fixed number of columns (stacked within each column).
    private static func fixedColumns(
        in area: LayoutRect,
        columnCount: Int,
        count: Int,
        gap: Double,
        fill: LayoutColumnFill = .leading
    ) -> [LayoutRect] {
        guard count > 0 else { return [] }
        let cols = min(max(1, columnCount), count)
        let colRects = columns(in: area, count: cols, gap: gap)
        var sizes = Array(repeating: count / cols, count: cols)
        let remainder = count % cols
        switch fill {
        case .leading:
            for index in 0..<remainder {
                sizes[index] += 1
            }
        case .trailing:
            for index in 0..<remainder {
                sizes[cols - 1 - index] += 1
            }
        }
        var frames: [LayoutRect] = []
        frames.reserveCapacity(count)
        for (column, size) in zip(colRects, sizes) where size > 0 {
            if size == 1 {
                frames.append(column)
            } else {
                frames.append(contentsOf: rows(in: column, count: size, gap: gap))
            }
        }
        return frames
    }
}
