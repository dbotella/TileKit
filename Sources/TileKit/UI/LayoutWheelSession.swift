import Foundation

public enum LayoutWheelSector: String, Sendable, Equatable, CaseIterable {
    case center
    case left
    case right
    case top
    case bottom
}

/// Organization type on the wheel (first decision — not a concrete main-edge layout).
public enum LayoutWheelOrganization: String, Sendable, Equatable, CaseIterable {
    case advisor
    case main
    case equal
    case grid
    case bsp

    public var displayName: String {
        switch self {
        case .advisor: return L10n.t(.orgAdvisor)
        case .main: return L10n.t(.orgMain)
        case .equal: return L10n.t(.orgEqual)
        case .grid: return L10n.t(.orgGrid)
        case .bsp: return L10n.t(.orgBSP)
        }
    }
}

public enum LayoutWheelLayer: String, Sendable, Equatable {
    /// First stroke: organization petal (or hub suggestion).
    case organization
    /// Second stroke (deeper flick): edge / axis / grid variant.
    case refine
}

/// Pure wheel state: **organization first**, then hierarchical refine.
public struct LayoutWheelSession: Equatable, Sendable {
    public var suggestions: [LayoutIntent]
    public var baseRatio: Double
    public var selectedSector: LayoutWheelSector
    public private(set) var layer: LayoutWheelLayer
    public private(set) var edgeRatio: Double
    public var deadZoneRadius: Double
    /// Distance past which a petal enters the refine ring (marking menu level 2).
    public var refineRadius: Double
    /// Refine: which edge when organization is `.main`.
    public private(set) var mainEdge: LayoutEdge
    /// Refine: axis when organization is `.equal`.
    public private(set) var equalAxis: LayoutAxis
    /// Refine: 2 = quarters-ish, nil = auto grid.
    public private(set) var gridColumns: Int?
    public var availableMains: [String]
    public private(set) var mainAppIndex: Int
    public private(set) var pointerDX: Double
    public private(set) var pointerDY: Double

    public init(
        suggestions: [LayoutIntent],
        ratio: Double = 0.6,
        /// Matches the HUD hub ring (~48pt) so petals engage just past the center chip.
        deadZoneRadius: Double = 48,
        refineRadius: Double? = nil,
        availableMains: [String] = [],
        preferredMain: String? = nil,
        preferredEdge: LayoutEdge = .left
    ) {
        self.suggestions = suggestions
        self.baseRatio = min(0.9, max(0.1, ratio))
        self.edgeRatio = self.baseRatio
        self.selectedSector = .center
        self.layer = .organization
        self.deadZoneRadius = deadZoneRadius
        self.refineRadius = refineRadius ?? (deadZoneRadius * 2.4)
        self.mainEdge = preferredEdge
        self.equalAxis = .horizontal
        self.gridColumns = 2
        self.availableMains = availableMains
        // Prefer an explicit/fuzzy match. Never silently fall through to
        // alphabetical[0] when a preferred name was given but didn't exact-match
        // (that made Ghostty win over "Grok" / "Grok Desktop").
        if let preferredMain,
           let index = Self.indexOfPreferred(preferredMain, in: availableMains)
        {
            self.mainAppIndex = index
        } else {
            self.mainAppIndex = 0
        }
        self.pointerDX = 0
        self.pointerDY = 0
    }

    /// Exact case-insensitive match, then containment either way
    /// ("Grok" ↔ "Grok Desktop").
    public static func indexOfPreferred(_ preferred: String, in names: [String]) -> Int? {
        let needle = preferred.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return nil }
        if let exact = names.firstIndex(where: {
            $0.localizedCaseInsensitiveCompare(needle) == .orderedSame
        }) {
            return exact
        }
        let lower = needle.lowercased()
        return names.firstIndex { name in
            let hay = name.lowercased()
            return hay.contains(lower) || lower.contains(hay)
        }
    }

    public var organization: LayoutWheelOrganization {
        switch selectedSector {
        case .center: return .advisor
        case .left: return .main
        case .right: return .equal
        case .top: return .grid
        case .bottom: return .bsp
        }
    }

    public var mainApp: String? {
        guard !availableMains.isEmpty else { return nil }
        let index = min(max(0, mainAppIndex), availableMains.count - 1)
        return availableMains[index]
    }

    public var pointerDistance: Double {
        (pointerDX * pointerDX + pointerDY * pointerDY).squareRoot()
    }

    public var pointerAngle: Double {
        atan2(pointerDY, pointerDX)
    }

    public var selectedIntent: LayoutIntent {
        var intent: LayoutIntent
        switch organization {
        case .advisor:
            intent = suggestions.first
                ?? LayoutIntent.main(edge: mainEdge, ratio: edgeRatio)
        case .main:
            intent = .main(edge: mainEdge, ratio: edgeRatio)
        case .equal:
            intent = .equal(axis: equalAxis)
        case .grid:
            intent = .grid(columns: gridColumns)
        case .bsp:
            intent = .bsp(ratio: edgeRatio)
        }
        intent.mainApp = mainApp
        return intent
    }

    /// Petal that matches the top advisor suggestion (nil → only the hub).
    public var recommendedSector: LayoutWheelSector? {
        guard let tip = suggestions.first else { return nil }
        switch tip.structure {
        case .main: return .left
        case .equal: return .right
        case .grid: return .top
        case .bsp: return .bottom
        case .center, .focus, .free: return nil
        }
    }

    /// Still on the hub, or on the petal that matches the suggestion’s structure.
    public var followsRecommendation: Bool {
        if selectedSector == .center { return true }
        return recommendedSector == selectedSector
    }

    public var recommendationLabel: String? {
        suggestions.first?.displayLabel
    }

    public var label: String {
        let org = organization.displayName
        let detail: String
        switch organization {
        case .advisor:
            detail = selectedIntent.displayLabel
        case .main:
            detail = "\(edgeWord(mainEdge)) · \(ratioWord(edgeRatio))"
        case .equal:
            detail = equalAxis == .horizontal ? "colonnes" : "lignes"
        case .grid:
            detail = gridColumns == 2 ? "quarts" : "auto"
        case .bsp:
            detail = ratioWord(edgeRatio)
        }
        let base: String
        if let mainApp {
            base = "\(org) · \(detail) · \(mainApp)"
        } else {
            base = "\(org) · \(detail)"
        }
        let withLayer: String
        if layer == .refine {
            withLayer = "\(base) · \(L10n.t(.wheelRefineLayer))"
        } else {
            withLayer = base
        }
        if followsRecommendation {
            return selectedSector == .center ? "★ \(withLayer)" : withLayer
        }
        if let reco = recommendationLabel {
            return L10n.t(.wheelRecoWas, withLayer, reco)
        }
        return withLayer
    }

    /// Fallback when HUD has no layout chrome yet.
    public var refineHint: String {
        WheelKeyChrome.azerty.legendLines.joined(separator: " · ")
    }

    /// `dx`/`dy` from **HUD center** (right+, down+). Hysteresis avoids flicker.
    public mutating func updatePointer(dx: Double, dy: Double) {
        pointerDX = dx
        pointerDY = dy
        let distance = (dx * dx + dy * dy).squareRoot()
        // Stickier center: leave past the hub, return only under 55% of it.
        if selectedSector == .center {
            guard distance >= deadZoneRadius else { return }
        } else if distance < deadZoneRadius * 0.55 {
            setSector(.center)
            return
        }

        // Level-2 marking: lock the org petal; only edge/axis follows the angle.
        if layer == .refine, selectedSector != .center {
            updateLayer(distance: distance, dx: dx, dy: dy)
            return
        }

        let candidate = Self.sector(dx: dx, dy: dy, prefer: selectedSector)

        // Angular hysteresis (~12°) around petal boundaries.
        if selectedSector != .center, selectedSector != candidate {
            let angle = atan2(dy, dx)
            let deg = angle * 180 / .pi
            let boundary: Double
            switch (selectedSector, candidate) {
            case (.right, .bottom), (.bottom, .right): boundary = 45
            case (.bottom, .left), (.left, .bottom): boundary = 135
            case (.left, .top), (.top, .left): boundary = -135
            case (.top, .right), (.right, .top): boundary = -45
            default:
                setSector(candidate)
                updateLayer(distance: distance, dx: dx, dy: dy)
                return
            }
            var delta = deg - boundary
            if delta > 180 { delta -= 360 }
            if delta < -180 { delta += 360 }
            if abs(delta) < 12 {
                updateLayer(distance: distance, dx: dx, dy: dy)
                return
            }
        }
        setSector(candidate)
        updateLayer(distance: distance, dx: dx, dy: dy)
    }

    private mutating func updateLayer(distance: Double, dx: Double, dy: Double) {
        guard selectedSector != .center else {
            layer = .organization
            return
        }
        if distance >= refineRadius {
            layer = .refine
            applyHierarchicalRefine(dx: dx, dy: dy)
        } else if layer == .refine, distance < refineRadius * 0.82 {
            layer = .organization
        } else if layer == .refine {
            applyHierarchicalRefine(dx: dx, dy: dy)
        }
    }

    /// Level-2 marking: angle picks edge / axis / grid variant.
    private mutating func applyHierarchicalRefine(dx: Double, dy: Double) {
        let edge = Self.edge(dx: dx, dy: dy)
        switch organization {
        case .main:
            mainEdge = edge
        case .equal:
            equalAxis = (edge == .left || edge == .right) ? .horizontal : .vertical
        case .grid:
            gridColumns = (edge == .left || edge == .right) ? 2 : nil
        case .bsp, .advisor:
            break
        }
    }

    private static func edge(dx: Double, dy: Double) -> LayoutEdge {
        // Pure angle — no dominant-axis bias (refine aims are often diagonal).
        let deg = atan2(dy, dx) * 180 / .pi
        switch deg {
        case -45..<45: return .right
        case 45..<135: return .bottom
        case -135 ..< -45: return .top
        default: return .left
        }
    }

    /// Cardinal petals with a dominant-axis bias so rough aim still hits the intended org.
    private static func sector(
        dx: Double,
        dy: Double,
        prefer: LayoutWheelSector
    ) -> LayoutWheelSector {
        let ax = abs(dx)
        let ay = abs(dy)
        // Clear horizontal / vertical aim — forgive diagonal wobble.
        if ax > ay * 1.2 {
            return dx >= 0 ? .right : .left
        }
        if ay > ax * 1.2 {
            return dy >= 0 ? .bottom : .top
        }
        // Near a diagonal: keep current petal when still plausible, else nearest angle.
        let deg = atan2(dy, dx) * 180 / .pi
        let byAngle: LayoutWheelSector
        switch deg {
        case -45..<45: byAngle = .right
        case 45..<135: byAngle = .bottom
        case -135 ..< -45: byAngle = .top
        default: byAngle = .left
        }
        if prefer != .center, prefer == byAngle { return prefer }
        return byAngle
    }

    public mutating func select(_ sector: LayoutWheelSector) {
        setSector(sector)
        // Place the virtual pointer on that petal so the HUD beam matches keyboard choice.
        let dist = deadZoneRadius + 48
        switch sector {
        case .center:
            pointerDX = 0
            pointerDY = 0
        case .right:
            pointerDX = dist
            pointerDY = 0
        case .left:
            pointerDX = -dist
            pointerDY = 0
        case .bottom:
            pointerDX = 0
            pointerDY = dist
        case .top:
            pointerDX = 0
            pointerDY = -dist
        }
    }

    private mutating func setSector(_ sector: LayoutWheelSector) {
        guard selectedSector != sector else { return }
        selectedSector = sector
        if sector == .center {
            layer = .organization
        }
        seedRefineFromSuggestionIfMatching()
    }

    /// Landing on the recommended petal inherits edge / axis / ratio from the tip.
    private mutating func seedRefineFromSuggestionIfMatching() {
        guard let tip = suggestions.first, recommendedSector == selectedSector else { return }
        switch organization {
        case .main:
            if let edge = tip.edge { mainEdge = edge }
            if let ratio = tip.ratio { edgeRatio = ratio }
        case .equal:
            if let axis = tip.axis { equalAxis = axis }
        case .grid:
            gridColumns = tip.columns ?? gridColumns
        case .bsp:
            if let ratio = tip.ratio { edgeRatio = ratio }
        case .advisor:
            break
        }
    }

    /// Refine within the current organization (not “always main-edge”).
    public mutating func cycleRefine() {
        switch organization {
        case .advisor:
            guard suggestions.count > 1 else { return }
            let first = suggestions.removeFirst()
            suggestions.append(first)
        case .main:
            mainEdge = nextEdge(mainEdge)
        case .equal:
            equalAxis = equalAxis == .horizontal ? .vertical : .horizontal
        case .grid:
            gridColumns = gridColumns == 2 ? nil : 2
        case .bsp:
            cycleRatioOnly()
        }
    }

    public mutating func cycleRatio() {
        switch organization {
        case .main, .bsp, .advisor:
            cycleRatioOnly()
        case .equal, .grid:
            cycleRefine()
        }
    }

    public mutating func cycleMainApp(forward: Bool = true) {
        guard availableMains.count > 1 else { return }
        if forward {
            mainAppIndex = (mainAppIndex + 1) % availableMains.count
        } else {
            mainAppIndex = (mainAppIndex - 1 + availableMains.count) % availableMains.count
        }
    }

    public mutating func applyKeyboardEdge(_ edge: LayoutEdge) {
        selectedSector = .left
        mainEdge = edge
    }

    private mutating func cycleRatioOnly() {
        let stepped = LayoutIntent.cycleRatio(
            LayoutIntent.main(edge: .left, ratio: edgeRatio)
        )
        edgeRatio = stepped.ratio ?? edgeRatio
    }

    private func nextEdge(_ edge: LayoutEdge) -> LayoutEdge {
        switch edge {
        case .left: return .right
        case .right: return .top
        case .top: return .bottom
        case .bottom: return .left
        }
    }

    private func edgeWord(_ edge: LayoutEdge) -> String {
        switch edge {
        case .left: return L10n.t(.edgeLeft)
        case .right: return L10n.t(.edgeRight)
        case .top: return L10n.t(.edgeTop)
        case .bottom: return L10n.t(.edgeBottom)
        }
    }

    private func ratioWord(_ ratio: Double) -> String {
        if abs(ratio - 0.5) < 0.03 { return "½" }
        if abs(ratio - 2.0 / 3.0) < 0.03 { return "⅔" }
        if abs(ratio - 0.22) < 0.03 { return L10n.t(.ratioSidebarWord) }
        if abs(ratio - 0.78) < 0.03 { return L10n.t(.ratioWideWord) }
        return String(format: "%.0f%%", ratio * 100)
    }
}
