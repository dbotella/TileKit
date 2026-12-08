import Foundation

/// Compatible single-shot placements (opt-in, off by default).
/// Positioning mirrors Rectangle-style snaps; paving reuses TileKit once-layouts.
public enum PlacementFamily: String, Sendable, Equatable, CaseIterable {
    case paving
    case positioning
}

public enum PlacementAction: String, Sendable, Equatable, CaseIterable, Identifiable {
    // Positioning (1 window)
    case leftHalf
    case rightHalf
    case topHalf
    case bottomHalf
    case maximize
    case center
    case topLeft
    case topRight
    case bottomLeft
    case bottomRight
    case firstThird
    case centerThird
    case lastThird

    // Paving (Space, --once)
    case tileColumns
    case tileRows
    case tileAll

    public var id: String { rawValue }

    public var catalogID: String { "placement.\(rawValue)" }

    public var family: PlacementFamily {
        switch self {
        case .tileColumns, .tileRows, .tileAll:
            return .paving
        default:
            return .positioning
        }
    }

    /// Halves that cycle ½ → ⅔ → ⅓ when the same chord is repeated.
    public var isHalfCycle: Bool {
        switch self {
        case .leftHalf, .rightHalf, .topHalf, .bottomHalf: return true
        default: return false
        }
    }

    public var snapAction: RectangleSnapAction? {
        switch self {
        case .leftHalf: return .leftHalf
        case .rightHalf: return .rightHalf
        case .topHalf: return .topHalf
        case .bottomHalf: return .bottomHalf
        case .maximize: return .maximize
        case .center: return .center
        case .topLeft: return .topLeft
        case .topRight: return .topRight
        case .bottomLeft: return .bottomLeft
        case .bottomRight: return .bottomRight
        case .firstThird: return .firstThird
        case .centerThird: return .centerThird
        case .lastThird: return .lastThird
        case .tileColumns, .tileRows, .tileAll:
            return nil
        }
    }

    public var onceLayout: LayoutKind? {
        switch self {
        case .tileColumns: return .columns
        case .tileRows: return .rows
        case .tileAll: return .grid
        default: return nil
        }
    }

    /// Default chord tokens for the catalogue (empty = unassigned).
    public var defaultKeys: [String] {
        switch self {
        case .leftHalf: return ["⌃⌥", "←"]
        case .rightHalf: return ["⌃⌥", "→"]
        case .topHalf: return ["⌃⌥", "↑"]
        case .bottomHalf: return ["⌃⌥", "↓"]
        case .maximize: return ["⌃⌥", "Z"]
        case .center: return ["⌃⌥", "C"]
        case .topLeft: return ["⌃⌥", "U"]
        case .topRight: return ["⌃⌥", "I"]
        case .bottomLeft: return ["⌃⌥", "J"]
        case .bottomRight: return ["⌃⌥", "K"]
        case .firstThird: return ["⌃⌥", "E"]
        case .centerThird: return ["⌃⌥", "F"]
        case .lastThird: return ["⌃⌥", "G"]
        case .tileColumns, .tileRows, .tileAll:
            return []
        }
    }

    public static func from(snap: RectangleSnapAction) -> PlacementAction {
        switch snap {
        case .leftHalf: return .leftHalf
        case .rightHalf: return .rightHalf
        case .topHalf: return .topHalf
        case .bottomHalf: return .bottomHalf
        case .maximize: return .maximize
        case .center: return .center
        case .topLeft: return .topLeft
        case .topRight: return .topRight
        case .bottomLeft: return .bottomLeft
        case .bottomRight: return .bottomRight
        case .firstThird: return .firstThird
        case .centerThird: return .centerThird
        case .lastThird: return .lastThird
        }
    }

    public static var positioningCases: [PlacementAction] {
        allCases.filter { $0.family == .positioning }
    }

    public static var pavingCases: [PlacementAction] {
        allCases.filter { $0.family == .paving }
    }

    /// CLI equivalent for once paving (`tilectl apply <kind> --once`).
    public var tilectlOnceCommand: String? {
        guard let kind = onceLayout else { return nil }
        return "tilectl apply \(kind.rawValue) --once"
    }
}

/// Per-action **shortcut** opt-in (off by default). Menu visibility is a separate master flag.
public enum PlacementBindingStore {
    public static let keyPrefix = "placement.enabled."
    public static let showInMenuKey = "placement.showInMenu"
    private static let migratedKey = "placement.legacySnapsMigrated.v1"
    private static let menuSemanticsMigratedKey = "placement.menuSemantics.v2"
    private static let rectangleRecoveredKey = "placement.rectangleChordsRecovered.v1"

    public static func defaultsKey(for action: PlacementAction) -> String {
        keyPrefix + action.rawValue
    }

    /// Master: show native Placer / Paver submenus (default **on**).
    public static func showInMenu(defaults: UserDefaults = .standard) -> Bool {
        if defaults.object(forKey: showInMenuKey) == nil { return true }
        return defaults.bool(forKey: showInMenuKey)
    }

    public static func setShowInMenu(_ enabled: Bool, defaults: UserDefaults = .standard) {
        defaults.set(enabled, forKey: showInMenuKey)
    }

    /// Whether the global chord for this action is armed (positioning only today).
    public static func isEnabled(
        _ action: PlacementAction,
        defaults: UserDefaults = .standard
    ) -> Bool {
        defaults.bool(forKey: defaultsKey(for: action))
    }

    public static func setEnabled(
        _ action: PlacementAction,
        _ enabled: Bool,
        defaults: UserDefaults = .standard
    ) {
        defaults.set(enabled, forKey: defaultsKey(for: action))
    }

    /// Any positioning snap shortcut currently enabled (for consume-policy / monitor).
    public static func anyPositioningEnabled(defaults: UserDefaults = .standard) -> Bool {
        PlacementAction.positioningCases.contains { isEnabled($0, defaults: defaults) }
    }

    /// Actions listed in the native menu for a family (all of them when master is on).
    public static func menuActions(
        family: PlacementFamily,
        defaults: UserDefaults = .standard
    ) -> [PlacementAction] {
        guard showInMenu(defaults: defaults) else { return [] }
        switch family {
        case .paving: return PlacementAction.pavingCases
        case .positioning: return PlacementAction.positioningCases
        }
    }

    /// Shortcut caption for menu trailing label — only when the chord is armed.
    public static func menuShortcutLabel(
        for action: PlacementAction,
        defaults: UserDefaults = .standard
    ) -> String? {
        guard isEnabled(action, defaults: defaults) else { return nil }
        return referenceShortcutLabel(for: action, defaults: defaults)
    }

    /// Always show the catalog chord in reference menus (learnability), even if disarmed.
    public static func referenceShortcutLabel(
        for action: PlacementAction,
        defaults: UserDefaults = .standard
    ) -> String? {
        _ = defaults
        let keys = action.defaultKeys
        guard !keys.isEmpty else { return nil }
        return keys.joined(separator: "")
    }

    public static func referenceShortcutArmed(
        for action: PlacementAction,
        defaults: UserDefaults = .standard
    ) -> Bool {
        isEnabled(action, defaults: defaults) && !(action.defaultKeys.isEmpty)
    }

    /// Migrate the pre-0.21 master `rectangleSnapsEnabled` flag into per-action shortcut toggles.
    public static func migrateLegacyIfNeeded(defaults: UserDefaults = .standard) {
        migrateMenuSemanticsIfNeeded(defaults: defaults)
        if defaults.object(forKey: migratedKey) == nil {
            defer { defaults.set(true, forKey: migratedKey) }

            let legacyOn = defaults.bool(forKey: RectangleSnap.enabledDefaultsKey)
            defaults.removeObject(forKey: RectangleSnap.enabledDefaultsKey)
            if legacyOn {
                for action in PlacementAction.positioningCases {
                    setEnabled(action, true, defaults: defaults)
                }
            }
        }
        recoverMissingRectangleChordsIfNeeded(defaults: defaults)
    }

    /// When at least one Rectangle chord is already armed, fill the unset ones
    /// (partial opt-in left halves/center without the rest of the classic set).
    public static func recoverMissingRectangleChordsIfNeeded(
        defaults: UserDefaults = .standard
    ) {
        guard defaults.object(forKey: rectangleRecoveredKey) == nil else { return }
        defer { defaults.set(true, forKey: rectangleRecoveredKey) }
        guard anyPositioningEnabled(defaults: defaults) else { return }
        for action in PlacementAction.positioningCases where !action.defaultKeys.isEmpty {
            if defaults.object(forKey: defaultsKey(for: action)) == nil {
                setEnabled(action, true, defaults: defaults)
            }
        }
    }

    /// 0.21.1 treated per-action toggles as menu visibility. Reset paving toggles that only
    /// meant “show in menu”; shortcuts stay opt-in. Menu master defaults on.
    public static func migrateMenuSemanticsIfNeeded(defaults: UserDefaults = .standard) {
        guard defaults.object(forKey: menuSemanticsMigratedKey) == nil else { return }
        defer { defaults.set(true, forKey: menuSemanticsMigratedKey) }
        if defaults.object(forKey: showInMenuKey) == nil {
            setShowInMenu(true, defaults: defaults)
        }
        // Paving never had global chords — clear stale “menu visibility” enables.
        for action in PlacementAction.pavingCases {
            defaults.removeObject(forKey: defaultsKey(for: action))
        }
    }
}
