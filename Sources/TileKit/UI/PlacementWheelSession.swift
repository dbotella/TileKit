import Foundation

/// Eight directions + hub for the Placement compass.
public enum PlacementWheelSlot: String, Sendable, Equatable, CaseIterable, Identifiable {
    case center
    case left
    case right
    case top
    case bottom
    case topLeft
    case topRight
    case bottomLeft
    case bottomRight

    public var id: String { rawValue }

    public var isCardinal: Bool {
        switch self {
        case .left, .right, .top, .bottom: return true
        default: return false
        }
    }

    public var isCorner: Bool {
        switch self {
        case .topLeft, .topRight, .bottomLeft, .bottomRight: return true
        default: return false
        }
    }

    public var baseSnap: RectangleSnapAction {
        switch self {
        case .center: return .maximize
        case .left: return .leftHalf
        case .right: return .rightHalf
        case .top: return .topHalf
        case .bottom: return .bottomHalf
        case .topLeft: return .topLeft
        case .topRight: return .topRight
        case .bottomLeft: return .bottomLeft
        case .bottomRight: return .bottomRight
        }
    }

    /// Legacy alias used by older HUD / menu helpers.
    public var defaultAction: PlacementAction {
        PlacementAction.from(snap: baseSnap)
    }
}

/// Size rung for cardinals (½ → ⅔ → ⅓). Hub uses index 0 = maximize, 1 = center.
public enum PlacementSizeStep: Int, Sendable, Equatable, CaseIterable, Identifiable {
    case half = 0
    case twoThirds = 1
    case oneThird = 2

    public var id: Int { rawValue }

    public var ratio: Double {
        switch self {
        case .half: return 0.5
        case .twoThirds: return 2.0 / 3.0
        case .oneThird: return 1.0 / 3.0
        }
    }

    public var label: String {
        switch self {
        case .half: return "½"
        case .twoThirds: return "⅔"
        case .oneThird: return "⅓"
        }
    }
}

/// Resolved compass aim → geometry (pure).
public struct PlacementCompassTarget: Equatable, Sendable {
    public var slot: PlacementWheelSlot
    public var sizeIndex: Int

    public init(slot: PlacementWheelSlot, sizeIndex: Int = 0) {
        self.slot = slot
        let maxIndex = Self.maxSizeIndex(for: slot)
        self.sizeIndex = min(max(0, sizeIndex), maxIndex)
    }

    public static func maxSizeIndex(for slot: PlacementWheelSlot) -> Int {
        if slot == .center { return 1 }
        if slot.isCardinal { return 2 }
        return 0
    }

    public var sizeStep: PlacementSizeStep {
        PlacementSizeStep(rawValue: min(sizeIndex, 2)) ?? .half
    }

    public var showsSizePills: Bool { slot.isCardinal }

    public var snapAction: RectangleSnapAction {
        if slot == .center {
            return sizeIndex == 0 ? .maximize : .center
        }
        return slot.baseSnap
    }

    public var placementAction: PlacementAction {
        PlacementAction.from(snap: snapAction)
    }

    /// Ratio for cardinal snaps; `nil` for corners / hub.
    public var ratio: Double? {
        guard slot.isCardinal else { return nil }
        return sizeStep.ratio
    }

    public func frame(in area: LayoutRect) -> LayoutRect {
        if let ratio {
            return RectangleSnap.frame(for: snapAction, ratio: ratio, in: area)
        }
        return RectangleSnap.frame(for: snapAction, in: area)
    }

    public var shortLabel: String {
        if slot == .center {
            return sizeIndex == 0
                ? RectangleSnap.displayLabel(for: .maximize)
                : RectangleSnap.displayLabel(for: .center)
        }
        if slot.isCardinal {
            let base = RectangleSnap.displayLabel(for: slot.baseSnap)
            if sizeIndex == 0 { return base }
            return "\(base) · \(sizeStep.label)"
        }
        return RectangleSnap.displayLabel(for: slot.baseSnap)
    }

    /// Unit-square cells for HUD glyphs (matches menu icon style).
    public var relativeCells: [PlacementMenuCell] {
        let unit = LayoutRect(x: 0, y: 0, width: 1, height: 1)
        let frame = self.frame(in: unit)
        return [
            PlacementMenuCell(
                x: frame.x, y: frame.y,
                width: frame.width, height: frame.height
            )
        ]
    }

    /// Keyboard navigation while the placement HUD is open (right hand on arrows).
    /// - Same cardinal again → cycle ½ → ⅔ → ⅓ (Rectangle-style).
    /// - Perpendicular cardinal → compose a quarter (left then up → top-left).
    /// - Anything else → jump to `requested` at size 0.
    public static func resolveKeyboard(
        current: PlacementCompassTarget?,
        requested: PlacementWheelSlot
    ) -> PlacementCompassTarget {
        guard let current else {
            return PlacementCompassTarget(slot: requested, sizeIndex: 0)
        }
        if current.slot == requested {
            let maxIndex = maxSizeIndex(for: requested)
            guard maxIndex > 0 else { return current }
            let next = (current.sizeIndex + 1) % (maxIndex + 1)
            return PlacementCompassTarget(slot: requested, sizeIndex: next)
        }
        if let corner = Self.corner(from: current.slot, toward: requested) {
            return PlacementCompassTarget(slot: corner, sizeIndex: 0)
        }
        return PlacementCompassTarget(slot: requested, sizeIndex: 0)
    }

    private static func corner(
        from: PlacementWheelSlot,
        toward: PlacementWheelSlot
    ) -> PlacementWheelSlot? {
        switch (from, toward) {
        case (.left, .top), (.top, .left): return .topLeft
        case (.left, .bottom), (.bottom, .left): return .bottomLeft
        case (.right, .top), (.top, .right): return .topRight
        case (.right, .bottom), (.bottom, .right): return .bottomRight
        default: return nil
        }
    }
}

/// Pure placement compass: direction → place, sizeIndex → ½/⅔/⅓ (or max/center).
public struct PlacementWheelSession: Equatable, Sendable {
    public var selected: PlacementWheelSlot
    public var sizeIndex: Int
    public var deadZoneRadius: Double

    public init(
        selected: PlacementWheelSlot = .center,
        sizeIndex: Int = 0,
        deadZoneRadius: Double = 48
    ) {
        self.selected = selected
        self.sizeIndex = min(max(0, sizeIndex), PlacementCompassTarget.maxSizeIndex(for: selected))
        self.deadZoneRadius = deadZoneRadius
    }

    public var target: PlacementCompassTarget {
        PlacementCompassTarget(slot: selected, sizeIndex: sizeIndex)
    }

    public var showsSizePills: Bool { target.showsSizePills }

    /// Compatibility with older call sites that expected a `PlacementAction`.
    public var action: PlacementAction { target.placementAction }

    /// Compatibility alias.
    public var variantIndex: Int {
        get { sizeIndex }
        set { sizeIndex = newValue }
    }

    public mutating func updatePointer(dx: Double, dy: Double) {
        let distance = (dx * dx + dy * dy).squareRoot()
        let next: PlacementWheelSlot
        if distance < deadZoneRadius {
            next = .center
        } else {
            next = Self.slot(dx: dx, dy: dy)
        }
        if next != selected {
            selected = next
            sizeIndex = 0
        }
    }

    public mutating func select(_ slot: PlacementWheelSlot) {
        selected = slot
        sizeIndex = 0
    }

    /// Keyboard / FSM path — keep the rung the chord already resolved.
    public mutating func apply(_ target: PlacementCompassTarget) {
        selected = target.slot
        sizeIndex = min(max(0, target.sizeIndex), PlacementCompassTarget.maxSizeIndex(for: target.slot))
    }

    public mutating func cycleSize() {
        let maxIndex = PlacementCompassTarget.maxSizeIndex(for: selected)
        guard maxIndex > 0 else { return }
        sizeIndex = (sizeIndex + 1) % (maxIndex + 1)
    }

    /// Compatibility alias for R / scroll handlers.
    public mutating func cycleVariant() {
        cycleSize()
    }

    /// AppKit-style deltas: +dx right, +dy down.
    public static func slot(dx: Double, dy: Double) -> PlacementWheelSlot {
        let angle = atan2(dy, dx) * 180 / .pi
        let normalized = angle < 0 ? angle + 360 : angle
        let index = Int(floor((normalized + 22.5) / 45.0)) % 8
        switch index {
        case 0: return .right
        case 1: return .bottomRight
        case 2: return .bottom
        case 3: return .bottomLeft
        case 4: return .left
        case 5: return .topLeft
        case 6: return .top
        default: return .topRight
        }
    }
}

public enum PlacementWheelHoldSettings {
    public static let defaultsKey = "placementWheelHoldEnabled"

    public static func isEnabled(defaults: UserDefaults = .standard) -> Bool {
        if defaults.object(forKey: defaultsKey) == nil {
            return PlacementBindingStore.anyPositioningEnabled(defaults: defaults)
        }
        return defaults.bool(forKey: defaultsKey)
    }

    public static func setEnabled(_ enabled: Bool, defaults: UserDefaults = .standard) {
        defaults.set(enabled, forKey: defaultsKey)
    }
}
