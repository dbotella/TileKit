import Foundation

/// Axis-aligned rectangle used by the pure layout engine.
/// Origin convention is caller-defined; the engine treats axes as opaque.
public struct LayoutRect: Equatable, Sendable, Codable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public var maxX: Double { x + width }
    public var maxY: Double { y + height }

    public func inset(by insets: LayoutEdgeInsets) -> LayoutRect {
        LayoutRect(
            x: x + insets.left,
            y: y + insets.top,
            width: max(0, width - insets.left - insets.right),
            height: max(0, height - insets.top - insets.bottom)
        )
    }
}

public struct LayoutSize: Equatable, Sendable, Codable {
    public var width: Double
    public var height: Double

    public static let zero = LayoutSize(width: 0, height: 0)

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }
}

public struct LayoutEdgeInsets: Equatable, Sendable, Codable {
    public var top: Double
    public var left: Double
    public var bottom: Double
    public var right: Double

    public static let zero = LayoutEdgeInsets(top: 0, left: 0, bottom: 0, right: 0)

    public init(top: Double, left: Double, bottom: Double, right: Double) {
        self.top = top
        self.left = left
        self.bottom = bottom
        self.right = right
    }
}

public enum LayoutKind: String, CaseIterable, Sendable, Codable {
    /// yabai-inspired binary space partition (persistent topology via `BSPSession`).
    case bsp
    case grid
    case columns
    case rows
    case thirds
    case twoThirdsLeft = "two-thirds-left"
    case twoThirdsRight = "two-thirds-right"
    /// Main pane at ½ — same family as two-thirds, balanced ratio.
    case halfLeft = "half-left"
    case halfRight = "half-right"
    case quarters
    /// CLI / legacy: two-column packing with leftovers on the right. Not shown in UI catalogs.
    case quartersRight = "quarters-right"
    /// Main pane at the session `mainRatio` (often ⅗) — wheel / R cycle, not a menu row.
    case mainLeft = "main-left"
    case mainRight = "main-right"
    case mainTop = "main-top"
    case mainBottom = "main-bottom"
    case centerMain = "center-main"
    case sidebarLeft = "sidebar-left"
    case sidebarRight = "sidebar-right"
    case topBanner = "top-banner"
    case stack
    case monocle
    case float
    case unmanaged

    public var category: LayoutCategory {
        switch self {
        case .bsp: return .topology
        case .grid, .quarters, .quartersRight: return .grid
        case .columns, .rows, .thirds: return .split
        case .halfLeft, .halfRight, .twoThirdsLeft, .twoThirdsRight,
             .mainLeft, .mainRight, .mainTop, .mainBottom, .centerMain,
             .sidebarLeft, .sidebarRight, .topBanner:
            return .main
        case .stack, .monocle: return .focus
        case .float, .unmanaged: return .free
        }
    }

    /// Shown in the ⌃⌥T selector grid (excludes session-ratio mains and legacy quarters-right).
    public var appearsInSelectorCatalog: Bool {
        switch self {
        case .mainLeft, .mainRight, .quartersRight:
            return false
        default:
            return true
        }
    }

    public var description: String {
        LayoutRegistry.descriptor(for: self).summary
    }

    public var displayName: String {
        L10n.t(localizedName)
    }

    /// Algorithms that maintain insert/remove topology rather than a one-shot assignment.
    public var supportsDynamicTopology: Bool {
        LayoutRegistry.descriptor(for: self).supportsDynamicTopology
    }
}

public enum LayoutCategory: String, CaseIterable, Sendable, Codable {
    case topology
    case split
    case main
    case grid
    case focus
    case free

    public var displayName: String {
        switch self {
        case .topology: return L10n.t(.categoryTopology)
        case .split: return L10n.t(.categorySplit)
        case .main: return L10n.t(.categoryMain)
        case .grid: return L10n.t(.categoryGrid)
        case .focus: return L10n.t(.categoryFocus)
        case .free: return L10n.t(.categoryFree)
        }
    }
}

public struct LayoutConfig: Equatable, Sendable, Codable {
    public var gap: Double
    public var padding: LayoutEdgeInsets
    /// Primary pane share for main-* layouts. Clamped to [0.1, 0.9].
    public var mainRatio: Double

    public init(gap: Double = 0, padding: LayoutEdgeInsets = .zero, mainRatio: Double = 0.6) {
        self.gap = max(0, gap)
        self.padding = padding
        self.mainRatio = min(0.9, max(0.1, mainRatio))
    }
}

public struct LayoutWindow: Equatable, Sendable, Codable {
    public var id: UInt32
    public var orderKey: UInt64
    public var minSize: LayoutSize

    public init(id: UInt32, orderKey: UInt64, minSize: LayoutSize = .zero) {
        self.id = id
        self.orderKey = orderKey
        self.minSize = minSize
    }
}

public struct LayoutPlan: Equatable, Sendable, Codable {
    public var kind: LayoutKind
    public var frames: [UInt32: LayoutRect]
    public var unmatched: [UInt32]
    public var orderedIDs: [UInt32]

    public init(kind: LayoutKind, frames: [UInt32: LayoutRect], unmatched: [UInt32], orderedIDs: [UInt32]) {
        self.kind = kind
        self.frames = frames
        self.unmatched = unmatched
        self.orderedIDs = orderedIDs
    }
}

enum LayoutSplit {
    /// Split `total` into `count` lengths with `gap` between cells. Remainder pixels
    /// (in Double space) go to the earliest cells via floor+remainder distribution.
    static func lengths(total: Double, count: Int, gap: Double) -> [Double] {
        guard count > 0 else { return [] }
        guard count == 1 else {
            let gapTotal = gap * Double(count - 1)
            let available = max(0, total - gapTotal)
            return distribute(available, into: count)
        }
        return [total]
    }

    static func distribute(_ total: Double, into count: Int) -> [Double] {
        guard count > 0 else { return [] }
        // Work in hundredths of a point for stable remainder assignment.
        let units = Int((total * 100.0).rounded(.down))
        let base = units / count
        let rem = units % count
        return (0..<count).map { index in
            Double(base + (index < rem ? 1 : 0)) / 100.0
        }
    }

    static func placeHorizontally(in area: LayoutRect, widths: [Double], gap: Double) -> [LayoutRect] {
        var x = area.x
        var frames: [LayoutRect] = []
        for (index, width) in widths.enumerated() {
            frames.append(LayoutRect(x: x, y: area.y, width: width, height: area.height))
            x += width
            if index < widths.count - 1 {
                x += gap
            }
        }
        return frames
    }

    static func placeVertically(in area: LayoutRect, heights: [Double], gap: Double) -> [LayoutRect] {
        var y = area.y
        var frames: [LayoutRect] = []
        for (index, height) in heights.enumerated() {
            frames.append(LayoutRect(x: area.x, y: y, width: area.width, height: height))
            y += height
            if index < heights.count - 1 {
                y += gap
            }
        }
        return frames
    }
}
