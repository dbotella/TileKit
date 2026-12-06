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

/// Parametric layout choice. Stable `LayoutKind` ids remain aliases of exact intents.
public struct LayoutIntent: Equatable, Sendable, Codable {
    public var structure: LayoutStructure
    public var edge: LayoutEdge?
    public var axis: LayoutAxis?
    public var ratio: Double?
    public var columns: Int?
    public var focusMode: LayoutFocusMode?
    public var freeMode: LayoutFreeMode?
    public var mainApp: String?

    public init(
        structure: LayoutStructure,
        edge: LayoutEdge? = nil,
        axis: LayoutAxis? = nil,
        ratio: Double? = nil,
        columns: Int? = nil,
        focusMode: LayoutFocusMode? = nil,
        freeMode: LayoutFreeMode? = nil,
        mainApp: String? = nil
    ) {
        self.structure = structure
        self.edge = edge
        self.axis = axis
        self.ratio = ratio.map { min(0.9, max(0.1, $0)) }
        self.columns = columns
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

    public static func grid(columns: Int? = nil) -> LayoutIntent {
        LayoutIntent(structure: .grid, columns: columns)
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
        case .sidebarLeft: return .main(edge: .left, ratio: 0.22)
        case .sidebarRight: return .main(edge: .right, ratio: 0.22)
        case .topBanner: return .main(edge: .top, ratio: 0.28)
        case .centerMain: return .center(ratio: config.mainRatio)
        case .columns: return .equal(axis: .horizontal)
        case .rows: return .equal(axis: .vertical)
        case .thirds: return .equal(axis: .horizontal, columns: 3)
        case .quarters: return .grid(columns: 2)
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
                (.mainLeft, config.mainRatio), (.twoThirdsLeft, 2.0 / 3.0), (.sidebarLeft, 0.22),
                (.mainRight, config.mainRatio), (.twoThirdsRight, 2.0 / 3.0), (.sidebarRight, 0.22),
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
        case .grid: return columns == 2 ? .quarters : .grid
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
        switch structure {
        case .main:
            let side = edge.map(Self.edgePhrase) ?? "principal"
            let prop = Self.ratioPhrase(ratio ?? 0.6)
            return "\(side), \(prop)"
        case .center:
            return "centré, \(Self.ratioPhrase(ratio ?? 0.6))"
        case .equal:
            if columns == 3 { return "tiers égaux" }
            return axis == .vertical ? "lignes égales" : "colonnes égales"
        case .grid:
            return columns == 2 ? "quarts" : "grille"
        case .bsp:
            return "BSP"
        case .focus:
            return focusMode == .monocle ? "monocle" : "pile"
        case .free:
            return freeMode == .unmanaged ? "non géré" : "flottant"
        }
    }

    private static func edgePhrase(_ edge: LayoutEdge) -> String {
        switch edge {
        case .left: return "à gauche"
        case .right: return "à droite"
        case .top: return "en haut"
        case .bottom: return "en bas"
        }
    }

    private static func ratioPhrase(_ ratio: Double) -> String {
        if abs(ratio - 0.5) < 0.02 { return "½" }
        if abs(ratio - (2.0 / 3.0)) < 0.02 { return "⅔" }
        if abs(ratio - 0.22) < 0.02 { return "bande" }
        if abs(ratio - 0.28) < 0.02 { return "bannière" }
        if abs(ratio - 0.78) < 0.02 { return "large" }
        if abs(ratio - 0.6) < 0.02 { return "⅗" }
        let pct = Int((ratio * 100).rounded())
        return "\(pct)%"
    }

    /// Effective ratio for geometry (falls back to config).
    public func resolvedRatio(config: LayoutConfig) -> Double {
        ratio ?? config.mainRatio
    }
}
