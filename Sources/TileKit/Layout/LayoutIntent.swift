import Foundation

public enum LayoutStructure: String, Sendable, Equatable, Codable, CaseIterable {
    case main
    case center
    case equal
    case grid
    case bsp
    case focus
    case free
}

public enum LayoutEdge: String, Sendable, Equatable, Codable, CaseIterable {
    case left
    case right
    case top
    case bottom
}

public enum LayoutAxis: String, Sendable, Equatable, Codable, CaseIterable {
    /// Vertical strips side-by-side (columns).
    case horizontal
    /// Horizontal strips stacked (rows).
    case vertical
}

public enum LayoutFocusMode: String, Sendable, Equatable, Codable, CaseIterable {
    case stack
    case monocle
}

public enum LayoutFreeMode: String, Sendable, Equatable, Codable, CaseIterable {
    case float
    case unmanaged
}

/// Where leftover windows go when a fixed column count does not divide evenly.
public enum LayoutColumnFill: String, Sendable, Equatable, Codable, CaseIterable {
    /// Extra windows pack into the left columns first (current Quarters default).
    case leading
    /// Extra windows pack into the right columns first (mirror).
    case trailing
}

/// Parametric layout choice. Stable `LayoutKind` ids remain aliases of exact intents.
public struct LayoutIntent: Equatable, Sendable, Codable {
    public var structure: LayoutStructure
    public var edge: LayoutEdge?
    public var axis: LayoutAxis?
    public var ratio: Double?
    public var columns: Int?
    public var columnFill: LayoutColumnFill?
    public var focusMode: LayoutFocusMode?
    public var freeMode: LayoutFreeMode?
    public var mainApp: String?

    public init(
        structure: LayoutStructure,
        edge: LayoutEdge? = nil,
        axis: LayoutAxis? = nil,
        ratio: Double? = nil,
        columns: Int? = nil,
        columnFill: LayoutColumnFill? = nil,
        focusMode: LayoutFocusMode? = nil,
        freeMode: LayoutFreeMode? = nil,
        mainApp: String? = nil
    ) {
        self.structure = structure
        self.edge = edge
        self.axis = axis
        self.ratio = ratio.map { min(0.9, max(0.1, $0)) }
        self.columns = columns
        self.columnFill = columnFill
        self.focusMode = focusMode
        self.freeMode = freeMode
        self.mainApp = mainApp
    }

    // MARK: - Factories

    public static func main(edge: LayoutEdge, ratio: Double, mainApp: String? = nil) -> LayoutIntent {
        LayoutIntent(structure: .main, edge: edge, ratio: ratio, mainApp: mainApp)
    }

    public static func center(ratio: Double, mainApp: String? = nil) -> LayoutIntent {
        LayoutIntent(structure: .center, ratio: ratio, mainApp: mainApp)
    }

    public static func equal(axis: LayoutAxis, columns: Int? = nil) -> LayoutIntent {
        LayoutIntent(structure: .equal, axis: axis, columns: columns)
    }

    public static func grid(
        columns: Int? = nil,
        columnFill: LayoutColumnFill = .leading
    ) -> LayoutIntent {
        LayoutIntent(
            structure: .grid,
            columns: columns,
            columnFill: columnFill == .leading ? nil : columnFill
        )
    }

    public static func bsp(ratio: Double? = nil) -> LayoutIntent {
        LayoutIntent(structure: .bsp, ratio: ratio)
    }

    public static func focus(_ mode: LayoutFocusMode) -> LayoutIntent {
        LayoutIntent(structure: .focus, focusMode: mode)
    }

    public static func free(_ mode: LayoutFreeMode) -> LayoutIntent {
        LayoutIntent(structure: .free, freeMode: mode)
    }

    public static func forArrow(_ edge: LayoutEdge, ratio: Double = 0.6) -> LayoutIntent {
        .main(edge: edge, ratio: ratio)
    }

    /// True when one window occupies a larger / central primary pane.
    public var usesPrimaryPane: Bool {
        switch structure {
        case .main, .center, .bsp:
            return true
        case .equal, .grid, .focus, .free:
            return false
        }
    }

    /// Ratio steps for hold-key / repeated-arrow cycling on main/center.
    public static let ratioCycleSteps: [Double] = [0.5, 0.6, 2.0 / 3.0, 0.78, 0.22]

    public static func cycleRatio(_ intent: LayoutIntent) -> LayoutIntent {
        guard intent.structure == .main || intent.structure == .center else { return intent }
        let current = intent.ratio ?? 0.6
        let steps = ratioCycleSteps
        let index = steps.enumerated().min(by: { abs($0.element - current) < abs($1.element - current) })?.offset ?? 0
        let next = steps[(index + 1) % steps.count]
        var copy = intent
        copy.ratio = next
        return copy
    }

    // MARK: - Alias mapping

    public static func from(kind: LayoutKind, config: LayoutConfig = LayoutConfig()) -> LayoutIntent {
        switch kind {
        case .mainLeft: return .main(edge: .left, ratio: config.mainRatio)
        case .mainRight: return .main(edge: .right, ratio: config.mainRatio)
        case .mainTop: return .main(edge: .top, ratio: config.mainRatio)
        case .mainBottom: return .main(edge: .bottom, ratio: config.mainRatio)
        case .twoThirdsLeft: return .main(edge: .left, ratio: 2.0 / 3.0)
        case .twoThirdsRight: return .main(edge: .right, ratio: 2.0 / 3.0)
        case .halfLeft: return .main(edge: .left, ratio: 0.5)
        case .halfRight: return .main(edge: .right, ratio: 0.5)
        case .sidebarLeft: return .main(edge: .left, ratio: 0.22)
        case .sidebarRight: return .main(edge: .right, ratio: 0.22)
        case .topBanner: return .main(edge: .top, ratio: 0.28)
        case .centerMain: return .center(ratio: config.mainRatio)
        case .columns: return .equal(axis: .horizontal)
        case .rows: return .equal(axis: .vertical)
        case .thirds: return .equal(axis: .horizontal, columns: 3)
        case .quarters: return .grid(columns: 2, columnFill: .leading)
        case .quartersRight: return .grid(columns: 2, columnFill: .trailing)
        case .grid: return .grid(columns: nil)
        case .bsp: return .bsp(ratio: config.mainRatio)
        case .stack: return .focus(.stack)
        case .monocle: return .focus(.monocle)
        case .float: return .free(.float)
        case .unmanaged: return .free(.unmanaged)
        }
    }

    /// Exact alias when parameters match a built-in kind; otherwise `nil`.
    public func closestAlias(config: LayoutConfig = LayoutConfig()) -> LayoutKind? {
        for kind in LayoutKind.allCases {
            if Self.from(kind: kind, config: config).matches(self) {
                return kind
            }
        }
        return nil
    }

    /// Prefer an applyable alias: exact match, else nearest main/center ratio on same edge.
    public func resolveAlias(config: LayoutConfig = LayoutConfig()) -> LayoutKind {
        if let exact = closestAlias(config: config) { return exact }
        switch structure {
        case .main:
            guard let edge else { return .bsp }
            let candidates: [(LayoutKind, Double)] = [
                (.halfLeft, 0.5), (.twoThirdsLeft, 2.0 / 3.0), (.mainLeft, config.mainRatio), (.sidebarLeft, 0.22),
                (.halfRight, 0.5), (.twoThirdsRight, 2.0 / 3.0), (.mainRight, config.mainRatio), (.sidebarRight, 0.22),
                (.mainTop, config.mainRatio), (.topBanner, 0.28),
                (.mainBottom, config.mainRatio),
            ].filter { Self.from(kind: $0.0, config: config).edge == edge }
            let target = ratio ?? config.mainRatio
            return candidates.min(by: { abs($0.1 - target) < abs($1.1 - target) })?.0
                ?? defaultMainAlias(edge: edge)
        case .center: return .centerMain
        case .equal:
            if columns == 3 { return .thirds }
            return axis == .vertical ? .rows : .columns
        case .grid:
            if columns == 2 {
                return columnFill == .trailing ? .quartersRight : .quarters
            }
            return .grid
        case .bsp: return .bsp
        case .focus: return focusMode == .monocle ? .monocle : .stack
        case .free: return freeMode == .unmanaged ? .unmanaged : .float
        }
    }

    private func defaultMainAlias(edge: LayoutEdge) -> LayoutKind {
        switch edge {
        case .left: return .mainLeft
        case .right: return .mainRight
        case .top: return .mainTop
        case .bottom: return .mainBottom
        }
    }

    public func matches(_ other: LayoutIntent, ratioTolerance: Double = 0.02) -> Bool {
        guard structure == other.structure else { return false }
        guard edge == other.edge else { return false }
        guard axis == other.axis else { return false }
        guard columns == other.columns else { return false }
        guard (columnFill ?? .leading) == (other.columnFill ?? .leading) else { return false }
        guard focusMode == other.focusMode else { return false }
        guard freeMode == other.freeMode else { return false }
        switch (ratio, other.ratio) {
        case (nil, nil): return true
        case let (a?, b?): return abs(a - b) <= ratioTolerance
        default: return false
        }
    }

    // MARK: - Labels

    public var displayLabel: String {
        displayLabel(language: AppLanguageStore.resolved())
    }

    public func displayLabel(language: TileKitLanguage) -> String {
        switch structure {
        case .main:
            let side = edge.map { Self.edgePhrase($0, language: language) } ?? L10n.t(.edgePrincipal, language: language)
            let prop = Self.ratioPhrase(ratio ?? 0.6, language: language)
            return "\(side), \(prop)"
        case .center:
            return "\(L10n.t(.intentCentered, language: language)), \(Self.ratioPhrase(ratio ?? 0.6, language: language))"
        case .equal:
            if columns == 3 { return L10n.t(.intentEqualThirds, language: language) }
            return axis == .vertical
                ? L10n.t(.intentEqualRows, language: language)
                : L10n.t(.intentEqualColumns, language: language)
        case .grid:
            if columns == 2 {
                return columnFill == .trailing
                    ? L10n.t(.layoutQuartersRight, language: language)
                    : L10n.t(.intentQuarters, language: language)
            }
            return L10n.t(.intentGrid, language: language)
        case .bsp:
            return L10n.t(.intentBSP, language: language)
        case .focus:
            return focusMode == .monocle
                ? L10n.t(.intentMonocle, language: language)
                : L10n.t(.intentStack, language: language)
        case .free:
            return freeMode == .unmanaged
                ? L10n.t(.intentUnmanaged, language: language)
                : L10n.t(.intentFloat, language: language)
        }
    }

    private static func edgePhrase(_ edge: LayoutEdge, language: TileKitLanguage) -> String {
        switch edge {
        case .left: return L10n.t(.edgeLeft, language: language)
        case .right: return L10n.t(.edgeRight, language: language)
        case .top: return L10n.t(.edgeTop, language: language)
        case .bottom: return L10n.t(.edgeBottom, language: language)
        }
    }

    private static func ratioPhrase(_ ratio: Double, language: TileKitLanguage) -> String {
        if abs(ratio - 0.5) < 0.02 { return L10n.t(.ratioHalf, language: language) }
        if abs(ratio - (2.0 / 3.0)) < 0.02 { return L10n.t(.ratioTwoThirds, language: language) }
        if abs(ratio - 0.22) < 0.02 { return L10n.t(.ratioBand, language: language) }
        if abs(ratio - 0.28) < 0.02 { return L10n.t(.ratioBanner, language: language) }
        if abs(ratio - 0.78) < 0.02 { return L10n.t(.ratioWide, language: language) }
        if abs(ratio - 0.6) < 0.02 { return L10n.t(.ratioThreeFifths, language: language) }
        let pct = Int((ratio * 100).rounded())
        return "\(pct)%"
    }

    /// Effective ratio for geometry (falls back to config).
    public func resolvedRatio(config: LayoutConfig) -> Double {
        ratio ?? config.mainRatio
    }
}
