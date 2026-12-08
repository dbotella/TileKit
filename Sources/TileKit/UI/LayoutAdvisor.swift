import Foundation

public enum DisplayOrientation: String, Sendable, Equatable {
    case landscape
    case portrait
    case square
}

/// Visual / recommendation state for one layout tile in the selector.
public enum LayoutSelectorState: String, Sendable, Equatable {
    case active
    case recommended
    case available
    case incompatible
}

/// Deterministic inputs for ranking layouts. No app identity scoring.
public struct AdvisorContext: Equatable, Sendable {
    public var windowCount: Int
    public var workArea: LayoutRect
    public var minimumSizes: [LayoutSize]
    public var activeKind: LayoutKind?
    public var config: LayoutConfig
    /// When set, suggestion candidates keep only this main edge (+ non-main structures).
    public var preferredMainEdge: LayoutEdge?
    /// Owner name for suggestion labels (`MenuLayoutLabeling`).
    public var mainOwnerName: String?

    public init(
        windowCount: Int,
        workArea: LayoutRect,
        minimumSizes: [LayoutSize] = [],
        activeKind: LayoutKind? = nil,
        config: LayoutConfig = LayoutConfig(gap: 8, padding: .zero, mainRatio: 0.6),
        preferredMainEdge: LayoutEdge? = nil,
        mainOwnerName: String? = nil
    ) {
        self.windowCount = max(0, windowCount)
        self.workArea = workArea
        self.minimumSizes = minimumSizes
        self.activeKind = activeKind
        self.config = config
        self.preferredMainEdge = preferredMainEdge
        self.mainOwnerName = mainOwnerName
    }

    public var aspectRatio: Double {
        guard workArea.height > 0 else { return 1 }
        return workArea.width / workArea.height
    }

    public var orientation: DisplayOrientation {
        if abs(aspectRatio - 1) < 0.08 { return .square }
        return aspectRatio > 1 ? .landscape : .portrait
    }

    public var isUltrawide: Bool { aspectRatio >= 2.0 }
    public var isNarrow: Bool { workArea.width > 0 && workArea.width < 1400 }

    public var maxMinimumWidth: Double {
        minimumSizes.map(\.width).max() ?? 0
    }

    public var maxMinimumHeight: Double {
        minimumSizes.map(\.height).max() ?? 0
    }
}

public struct LayoutEvaluation: Equatable, Sendable {
    public var kind: LayoutKind
    public var score: Int
    public var isCompatible: Bool
    public var reasons: [String]
    public var smallestCellWidth: Double
    public var smallestCellHeight: Double

    public init(
        kind: LayoutKind,
        score: Int,
        isCompatible: Bool,
        reasons: [String],
        smallestCellWidth: Double,
        smallestCellHeight: Double
    ) {
        self.kind = kind
        self.score = score
        self.isCompatible = isCompatible
        self.reasons = reasons
        self.smallestCellWidth = smallestCellWidth
        self.smallestCellHeight = smallestCellHeight
    }
}

/// Ranked parametric suggestion for the wheel / Suggested row.
public struct LayoutIntentSuggestion: Equatable, Sendable {
    public var intent: LayoutIntent
    public var kind: LayoutKind
    public var score: Int
    public var label: String
    public var isCompatible: Bool

    public init(
        intent: LayoutIntent,
        kind: LayoutKind,
        score: Int,
        label: String,
        isCompatible: Bool
    ) {
        self.intent = intent
        self.kind = kind
        self.score = score
        self.label = label
        self.isCompatible = isCompatible
    }
}

/// Ranks built-in layouts from real desk context. Never auto-applies a layout.
public enum LayoutAdvisor {

    // MARK: - Context-aware API

    public static func evaluate(kind: LayoutKind, context: AdvisorContext) -> LayoutEvaluation {
        let base = score(kind: kind, windowCount: context.windowCount)
        var score = base
        var reasons: [String] = [countFitReason(kind: kind, windowCount: context.windowCount, base: base)]
        let geometry = probeGeometry(kind: kind, context: context)
        let minW = context.maxMinimumWidth
        let minH = context.maxMinimumHeight

        var compatible = true
        let minimumWindows = LayoutReferenceMenuModel.minimumWindowCount(for: kind)
        if LayoutRegistry.descriptor(for: kind).mutatesWindows,
           context.windowCount > 0,
           context.windowCount < minimumWindows
        {
            compatible = false
            reasons.append(L10n.t(.menuRefNeedsWindows, minimumWindows))
            score = min(score, 15)
        }
        if LayoutRegistry.descriptor(for: kind).mutatesWindows, context.windowCount > 0 {
            if geometry.smallestWidth + 0.5 < minW || geometry.smallestHeight + 0.5 < minH {
                compatible = false
                reasons.append("Cells would fall below the window minimum size")
                score = min(score, 20)
            } else if compatible, minW > 0 || minH > 0 {
                reasons.append("Cells fit the open windows")
                score = min(100, score + 4)
            }
        }

        // Orientation / work-area shaping.
        switch context.orientation {
        case .landscape, .square:
            switch kind {
            case .columns, .thirds, .halfLeft, .halfRight, .twoThirdsLeft, .twoThirdsRight,
                 .sidebarLeft, .sidebarRight, .mainLeft, .mainRight, .centerMain:
                score = min(100, score + (context.isUltrawide ? 12 : 4))
                reasons.append(context.isUltrawide ? "Suited to a wide screen" : "Suited to a landscape desk")
            case .rows, .mainTop, .mainBottom, .topBanner:
                score = max(0, score - (context.isUltrawide ? 18 : 6))
                reasons.append(context.isUltrawide ? "Stacked rows waste a wide screen" : "Rows are less natural in landscape")
            default:
                break
            }
        case .portrait:
            switch kind {
            case .rows, .mainTop, .mainBottom, .topBanner, .stack:
                score = min(100, score + 10)
                reasons.append("Suited to a tall screen")
            case .columns, .thirds, .sidebarLeft, .sidebarRight:
                score = max(0, score - 12)
                reasons.append("Too many columns for a tall screen")
            default:
                break
            }
        }

        if context.isNarrow {
            let crampedVertical =
                kind == .thirds
                || kind == .centerMain
                || (kind == .columns && context.windowCount >= 3)
                || ((kind == .quarters || kind == .quartersRight) && context.windowCount >= 4)
            if crampedVertical {
                score = max(0, score - 14)
                reasons.append("Too many vertical strips for this narrow desk")
            } else if kind == .mainLeft || kind == .mainRight || kind == .halfLeft || kind == .halfRight
                || kind == .twoThirdsLeft || kind == .twoThirdsRight
                || kind == .bsp || kind == .sidebarLeft || kind == .sidebarRight
            {
                score = min(100, score + 6)
                reasons.append("Keeps a clear primary pane on a narrow desk")
            }
        }

        // Soft capacity: layouts that create many thin strips on small widths.
        if context.windowCount >= 3, context.workArea.width > 0 {
            let stripBudget = context.workArea.width / Double(max(context.windowCount, 1))
            if stripBudget < 320, kind == .columns || kind == .thirds {
                score = max(0, score - 10)
                reasons.append("Columns would be too tight")
            }
        }

        if !compatible {
            score = min(score, 15)
        }

        return LayoutEvaluation(
            kind: kind,
            score: score,
            isCompatible: compatible || !LayoutRegistry.descriptor(for: kind).mutatesWindows,
            reasons: reasons,
            smallestCellWidth: geometry.smallestWidth,
            smallestCellHeight: geometry.smallestHeight
        )
    }

    /// One plain-language sentence for Suggested rows (no scores / debug tokens).
    public static func userFacingReason(evaluation: LayoutEvaluation, context: AdvisorContext) -> String {
        if !evaluation.isCompatible {
            return evaluation.reasons.first(where: { $0.localizedCaseInsensitiveContains("minimum") })
                ?? "Not enough room for the open windows"
        }
        if let preferred = evaluation.reasons.first(where: {
            $0.hasPrefix("Suited") || $0.hasPrefix("Ideal") || $0.hasPrefix("Keeps") || $0.hasPrefix("Good")
        }) {
            return preferred
        }
        let n = context.windowCount
        let name = evaluation.kind.displayName
        if n <= 0 { return "No windows to tile" }
        if n == 1 { return "Simple layout for a single window" }
        return "Good fit for \(n) windows — \(name)"
    }

    private static func countFitReason(kind: LayoutKind, windowCount: Int, base: Int) -> String {
        let n = windowCount
        switch kind {
        case .unmanaged:
            return n == 0 ? "Nothing to tile on this Space" : "Leaves windows unmanaged"
        case .monocle, .stack:
            return n == 1 ? "Ideal for a single window" : "Better when only one window is open"
        case .columns, .rows, .halfLeft, .halfRight, .mainLeft, .mainRight, .mainTop, .mainBottom,
             .twoThirdsLeft, .twoThirdsRight:
            return n == 2 ? "Ideal for two windows side by side" : "Works well with a few open windows"
        case .thirds:
            return n == 3 ? "Ideal for three equal columns" : "Built around three columns"
        case .quarters, .quartersRight, .grid:
            return n >= 4 ? "Ideal for a 2×2 (or denser) grid" : "Needs at least four windows"
        case .bsp:
            return n >= 3 ? "Ideal for several windows on a large desk" : "Grows with each new window"
        default:
            return base >= 80 ? "Strong match for the current window count" : "Usable with the current window count"
        }
    }

    /// Candidate intents the advisor considers (wheel center + Suggested 1–3).
    public static func candidateIntents(config: LayoutConfig) -> [LayoutIntent] {
        let ratio = config.mainRatio
        // Prefer explicit ½ / ⅔ presets in suggestions; session ratio (often ⅗) stays on R / wheel.
        return [
            .main(edge: .left, ratio: 0.5),
            .main(edge: .left, ratio: 2.0 / 3.0),
            .main(edge: .right, ratio: 0.5),
            .main(edge: .right, ratio: 2.0 / 3.0),
            .main(edge: .left, ratio: ratio),
            .main(edge: .right, ratio: ratio),
            .main(edge: .top, ratio: ratio),
            .main(edge: .bottom, ratio: ratio),
            .center(ratio: ratio),
            .equal(axis: .horizontal),
            .equal(axis: .vertical),
            .equal(axis: .horizontal, columns: 3),
            .grid(),
            .grid(columns: 2),
            .bsp(ratio: ratio),
            .focus(.stack),
            .focus(.monocle),
            .main(edge: .left, ratio: 0.22),
            .main(edge: .right, ratio: 0.22),
            .main(edge: .top, ratio: 0.28),
            .free(.float),
            .free(.unmanaged),
        ]
    }

    /// Candidates filtered to the preferred main edge (menu / suggestions).
    public static func candidateIntents(
        config: LayoutConfig,
        preferredEdge: LayoutEdge
    ) -> [LayoutIntent] {
        MainSideCatalog.filterMainIntents(candidateIntents(config: config), edge: preferredEdge)
    }

    public static func suggestedIntents(context: AdvisorContext, limit: Int = 3) -> [LayoutIntentSuggestion] {
        if context.windowCount == 0 {
            let intent = LayoutIntent.free(.unmanaged)
            return [
                LayoutIntentSuggestion(
                    intent: intent,
                    kind: .unmanaged,
                    score: 100,
                    label: intent.displayLabel,
                    isCompatible: true
                ),
            ]
        }

        let preferredEdge = context.preferredMainEdge
            let candidates = preferredEdge.map {
                candidateIntents(config: context.config, preferredEdge: $0)
            } ?? candidateIntents(config: context.config)

        var bestByKind: [LayoutKind: LayoutIntentSuggestion] = [:]
        for intent in candidates {
            let kind = intent.resolveAlias(config: context.config)
            let evaluation = evaluate(kind: kind, context: context)
            guard evaluation.isCompatible,
                  LayoutRegistry.descriptor(for: kind).mutatesWindows || kind == .float
            else { continue }
            let suggestion = LayoutIntentSuggestion(
                intent: intent,
                kind: kind,
                score: evaluation.score,
                label: MenuLayoutLabeling.label(
                    intent: intent,
                    mainOwnerName: context.mainOwnerName,
                    fallbackRatio: context.config.mainRatio
                ),
                isCompatible: evaluation.isCompatible
            )
            if let existing = bestByKind[kind] {
                if suggestion.score > existing.score
                    || (suggestion.score == existing.score
                        && suggestion.label.count < existing.label.count)
                {
                    bestByKind[kind] = suggestion
                }
            } else {
                bestByKind[kind] = suggestion
            }
        }

        let ranked = bestByKind.values.sorted { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.kind.rawValue < rhs.kind.rawValue
        }

        // Skip layouts that produce the same cell geometry for this desk
        // (e.g. quarts vs grille with 4 windows).
        var unique: [LayoutIntentSuggestion] = []
        var seenGeometry = Set<String>()
        for suggestion in ranked {
            let fingerprint = geometryFingerprint(kind: suggestion.kind, context: context)
            if seenGeometry.contains(fingerprint) { continue }
            seenGeometry.insert(fingerprint)
            unique.append(suggestion)
            if unique.count >= max(1, limit) { break }
        }
        return unique
    }

    public static func suggestedKinds(context: AdvisorContext, limit: Int = 3) -> [LayoutKind] {
        suggestedIntents(context: context, limit: limit).map(\.kind)
    }

    public static func isSuggested(_ kind: LayoutKind, context: AdvisorContext, limit: Int = 3) -> Bool {
        suggestedKinds(context: context, limit: limit).contains(kind)
    }

    public static func selectorState(kind: LayoutKind, context: AdvisorContext, limit: Int = 3) -> LayoutSelectorState {
        if context.activeKind == kind {
            return .active
        }
        let evaluation = evaluate(kind: kind, context: context)
        if !evaluation.isCompatible {
            return .incompatible
        }
        if isSuggested(kind, context: context, limit: limit) {
            return .recommended
        }
        return .available
    }

    public static func explanation(kind: LayoutKind, context: AdvisorContext) -> String {
        evaluate(kind: kind, context: context).reasons.joined(separator: "; ")
    }

    // MARK: - Legacy window-count API (deterministic baseline)

    public static func score(kind: LayoutKind, windowCount: Int) -> Int {
        let n = max(0, windowCount)
        switch kind {
        case .unmanaged:
            return n == 0 ? 100 : 15
        case .float:
            return n == 0 ? 40 : 25
        case .monocle, .stack:
            switch n {
            case 0: return 0
            case 1: return 95
            case 2: return 35
            default: return max(5, 40 - (n - 2) * 10)
            }
        case .columns, .rows:
            switch n {
            case 0: return 0
            case 1: return 40
            case 2: return 92
            case 3: return 88
            case 4: return 70
            default: return max(30, 75 - (n - 4) * 8)
            }
        case .thirds:
            switch n {
            case 0, 1: return 20
            case 2: return 55
            case 3: return 94
            case 4, 5, 6: return 82
            default: return max(35, 70 - (n - 6) * 5)
            }
        case .twoThirdsLeft, .twoThirdsRight, .halfLeft, .halfRight:
            switch n {
            case 0: return 0
            case 1: return 45
            case 2: return 91
            case 3, 4: return 84
            default: return max(30, 65 - (n - 4) * 6)
            }
        case .quarters, .quartersRight:
            switch n {
            case 0, 1, 2, 3: return 10
            case 4: return 95
            default: return min(92, 80 + (n - 4))
            }
        case .mainLeft, .mainRight, .mainTop, .mainBottom:
            switch n {
            case 0: return 0
            case 1: return 45
            case 2: return 90
            case 3, 4: return 86
            case 5: return 72
            default: return max(25, 65 - (n - 5) * 6)
            }
        case .centerMain:
            switch n {
            case 0, 1: return 0
            case 2: return 55
            case 3: return 90
            case 4, 5: return 80
            default: return max(20, 60 - (n - 5) * 8)
            }
        case .sidebarLeft, .sidebarRight:
            switch n {
            case 0: return 0
            case 1: return 35
            case 2: return 80
            case 3, 4: return 78
            default: return max(25, 60 - (n - 4) * 5)
            }
        case .topBanner:
            switch n {
            case 0: return 0
            case 1: return 40
            case 2: return 75
            case 3, 4: return 82
            default: return max(30, 70 - (n - 4) * 5)
            }
        case .grid:
            switch n {
            case 0, 1: return 10
            case 2: return 45
            case 3: return 70
            case 4: return 92
            default: return min(95, 80 + (n - 4))
            }
        case .bsp:
            switch n {
            case 0: return 0
            case 1: return 50
            case 2: return 85
            case 3, 4: return 90
            default: return min(96, 88 + min(n - 4, 6))
            }
        }
    }

    public static func suggestedKinds(windowCount: Int, limit: Int = 3) -> [LayoutKind] {
        suggestedKinds(
            context: AdvisorContext(
                windowCount: windowCount,
                workArea: LayoutRect(x: 0, y: 0, width: 1600, height: 1000)
            ),
            limit: limit
        )
    }

    public static func isSuggested(_ kind: LayoutKind, windowCount: Int, limit: Int = 3) -> Bool {
        suggestedKinds(windowCount: windowCount, limit: limit).contains(kind)
    }

    // MARK: - Geometry probe via real engine

    private struct GeometryProbe {
        var smallestWidth: Double
        var smallestHeight: Double
    }

    private static func probeGeometry(kind: LayoutKind, context: AdvisorContext) -> GeometryProbe {
        guard LayoutRegistry.descriptor(for: kind).mutatesWindows, context.windowCount > 0 else {
            return GeometryProbe(smallestWidth: context.workArea.width, smallestHeight: context.workArea.height)
        }
        let plan = LayoutRegistry.previewPlan(
            kind: kind,
            workArea: context.workArea,
            windowCount: context.windowCount,
            config: context.config
        )
        let frames = Array(plan.frames.values)
        guard let minW = frames.map(\.width).min(), let minH = frames.map(\.height).min() else {
            return GeometryProbe(smallestWidth: 0, smallestHeight: 0)
        }
        return GeometryProbe(smallestWidth: minW, smallestHeight: minH)
    }

    /// Stable signature of cell rectangles for the current desk (rounded to 4pt).
    private static func geometryFingerprint(kind: LayoutKind, context: AdvisorContext) -> String {
        guard LayoutRegistry.descriptor(for: kind).mutatesWindows, context.windowCount > 0 else {
            return "noop:\(kind.rawValue)"
        }
        let plan = LayoutRegistry.previewPlan(
            kind: kind,
            workArea: context.workArea,
            windowCount: context.windowCount,
            config: context.config
        )
        let cells = plan.frames.values
            .map { frame in
                let x = Int((frame.x / 4).rounded())
                let y = Int((frame.y / 4).rounded())
                let w = Int((frame.width / 4).rounded())
                let h = Int((frame.height / 4).rounded())
                return "\(x),\(y),\(w),\(h)"
            }
            .sorted()
        return cells.joined(separator: "|")
    }
}
