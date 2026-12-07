import Foundation

/// How the user primarily uses TileKit. Displayed value is always **derived** from settings.
public enum UsagePreset: String, Sendable, Equatable, CaseIterable, Identifiable {
    case placement
    case paving
    case both
    case custom

    public var id: String { rawValue }

    /// Presets the user can pick (not the derived Custom).
    public static var choosable: [UsagePreset] { [.placement, .paving, .both] }

    public var snapshot: UsageSnapshot {
        switch self {
        case .placement:
            return UsageSnapshot(
                daemonWanted: false,
                placementShortcutsEnabled: true,
                wheelHoldEnabled: false,
                placementWheelHoldEnabled: true,
                showPlacementInMenu: true,
                placeMenuStyle: .expandedTop,
                showPaveMenu: true,
                showChangeSuggestions: false,
                showDesksSection: false,
                showVerdictHeader: false,
                menuBarIconReflectsLayout: false
            )
        case .paving:
            return UsageSnapshot(
                daemonWanted: true,
                placementShortcutsEnabled: false,
                wheelHoldEnabled: true,
                placementWheelHoldEnabled: false,
                showPlacementInMenu: false,
                placeMenuStyle: .hidden,
                showPaveMenu: true,
                showChangeSuggestions: true,
                showDesksSection: true,
                showVerdictHeader: true,
                menuBarIconReflectsLayout: true
            )
        case .both:
            return UsageSnapshot(
                daemonWanted: true,
                placementShortcutsEnabled: true,
                wheelHoldEnabled: true,
                placementWheelHoldEnabled: true,
                showPlacementInMenu: true,
                placeMenuStyle: .submenu,
                showPaveMenu: true,
                showChangeSuggestions: true,
                showDesksSection: true,
                showVerdictHeader: true,
                menuBarIconReflectsLayout: true
            )
        case .custom:
            // Custom is never applied as a template; fall back to both-like visibility.
            return UsagePreset.both.snapshot
        }
    }

    public static func derive(from observed: UsageObservedState) -> UsagePreset {
        for preset in choosable {
            if observed.matches(preset.snapshot) { return preset }
        }
        return .custom
    }
}

public enum PlaceMenuStyle: String, Sendable, Equatable, CaseIterable {
    case hidden
    case submenu
    case expandedTop
}

public struct UsageSnapshot: Equatable, Sendable {
    public var daemonWanted: Bool
    public var placementShortcutsEnabled: Bool
    public var wheelHoldEnabled: Bool
    public var placementWheelHoldEnabled: Bool
    public var showPlacementInMenu: Bool
    public var placeMenuStyle: PlaceMenuStyle
    public var showPaveMenu: Bool
    public var showChangeSuggestions: Bool
    public var showDesksSection: Bool
    public var showVerdictHeader: Bool
    public var menuBarIconReflectsLayout: Bool

    public init(
        daemonWanted: Bool,
        placementShortcutsEnabled: Bool,
        wheelHoldEnabled: Bool,
        placementWheelHoldEnabled: Bool,
        showPlacementInMenu: Bool,
        placeMenuStyle: PlaceMenuStyle,
        showPaveMenu: Bool,
        showChangeSuggestions: Bool,
        showDesksSection: Bool,
        showVerdictHeader: Bool,
        menuBarIconReflectsLayout: Bool
    ) {
        self.daemonWanted = daemonWanted
        self.placementShortcutsEnabled = placementShortcutsEnabled
        self.wheelHoldEnabled = wheelHoldEnabled
        self.placementWheelHoldEnabled = placementWheelHoldEnabled
        self.showPlacementInMenu = showPlacementInMenu
        self.placeMenuStyle = placeMenuStyle
        self.showPaveMenu = showPaveMenu
        self.showChangeSuggestions = showChangeSuggestions
        self.showDesksSection = showDesksSection
        self.showVerdictHeader = showVerdictHeader
        self.menuBarIconReflectsLayout = menuBarIconReflectsLayout
    }
}

/// Observable flags used to derive the current usage.
public struct UsageObservedState: Equatable, Sendable {
    public var daemonWanted: Bool
    public var placementShortcutsEnabled: Bool
    public var wheelHoldEnabled: Bool
    public var placementWheelHoldEnabled: Bool
    public var showPlacementInMenu: Bool
    public var placeMenuStyle: PlaceMenuStyle
    public var showPaveMenu: Bool
    public var showChangeSuggestions: Bool
    public var showDesksSection: Bool
    public var showVerdictHeader: Bool
    public var menuBarIconReflectsLayout: Bool

    public init(
        daemonWanted: Bool,
        placementShortcutsEnabled: Bool,
        wheelHoldEnabled: Bool,
        placementWheelHoldEnabled: Bool,
        showPlacementInMenu: Bool,
        placeMenuStyle: PlaceMenuStyle,
        showPaveMenu: Bool,
        showChangeSuggestions: Bool,
        showDesksSection: Bool,
        showVerdictHeader: Bool,
        menuBarIconReflectsLayout: Bool
    ) {
        self.daemonWanted = daemonWanted
        self.placementShortcutsEnabled = placementShortcutsEnabled
        self.wheelHoldEnabled = wheelHoldEnabled
        self.placementWheelHoldEnabled = placementWheelHoldEnabled
        self.showPlacementInMenu = showPlacementInMenu
        self.placeMenuStyle = placeMenuStyle
        self.showPaveMenu = showPaveMenu
        self.showChangeSuggestions = showChangeSuggestions
        self.showDesksSection = showDesksSection
        self.showVerdictHeader = showVerdictHeader
        self.menuBarIconReflectsLayout = menuBarIconReflectsLayout
    }

    public init(snapshot: UsageSnapshot) {
        self.init(
            daemonWanted: snapshot.daemonWanted,
            placementShortcutsEnabled: snapshot.placementShortcutsEnabled,
            wheelHoldEnabled: snapshot.wheelHoldEnabled,
            placementWheelHoldEnabled: snapshot.placementWheelHoldEnabled,
            showPlacementInMenu: snapshot.showPlacementInMenu,
            placeMenuStyle: snapshot.placeMenuStyle,
            showPaveMenu: snapshot.showPaveMenu,
            showChangeSuggestions: snapshot.showChangeSuggestions,
            showDesksSection: snapshot.showDesksSection,
            showVerdictHeader: snapshot.showVerdictHeader,
            menuBarIconReflectsLayout: snapshot.menuBarIconReflectsLayout
        )
    }

    public func matches(_ snapshot: UsageSnapshot) -> Bool {
        daemonWanted == snapshot.daemonWanted
            && placementShortcutsEnabled == snapshot.placementShortcutsEnabled
            && wheelHoldEnabled == snapshot.wheelHoldEnabled
            && placementWheelHoldEnabled == snapshot.placementWheelHoldEnabled
            && showPlacementInMenu == snapshot.showPlacementInMenu
            && placeMenuStyle == snapshot.placeMenuStyle
            && showPaveMenu == snapshot.showPaveMenu
            && showChangeSuggestions == snapshot.showChangeSuggestions
            && showDesksSection == snapshot.showDesksSection
            && showVerdictHeader == snapshot.showVerdictHeader
            && menuBarIconReflectsLayout == snapshot.menuBarIconReflectsLayout
    }
}

public enum WheelHoldSettings {
    public static let defaultsKey = "wheelHoldEnabled"

    public static func isEnabled(defaults: UserDefaults = .standard) -> Bool {
        if defaults.object(forKey: defaultsKey) == nil { return true }
        return defaults.bool(forKey: defaultsKey)
    }

    public static func setEnabled(_ enabled: Bool, defaults: UserDefaults = .standard) {
        defaults.set(enabled, forKey: defaultsKey)
    }
}

/// Pointer → wheel aiming (ADR 028 poll). Aiming off by default after 0.28.6 flicker.
public enum WheelPointerSettings {
    public static let aimKey = "wheel.aimWithMouse"
    public static let expertFlickKey = "wheel.expertFlickWithMouse"

    /// Holding HUD follows the pointer. Default **off**.
    public static func aimWithMouseEnabled(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: aimKey)
    }

    public static func setAimWithMouseEnabled(_ enabled: Bool, defaults: UserDefaults = .standard) {
        defaults.set(enabled, forKey: aimKey)
    }

    /// Armed → Expert via mouse flick. Default **off** (same as aim — keyboard-only wheel for now).
    public static func expertFlickEnabled(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: expertFlickKey)
    }

    public static func setExpertFlickEnabled(_ enabled: Bool, defaults: UserDefaults = .standard) {
        defaults.set(enabled, forKey: expertFlickKey)
    }
}

public enum UsagePresetStore {
    public static let onboardingKey = "usage.onboardingCompleted.v1"
    public static let daemonWantedKey = "usage.daemonWanted"
    public static let placeMenuStyleKey = "usage.placeMenuStyle"
    public static let showPaveMenuKey = "usage.showPaveMenu"
    public static let showChangeKey = "usage.showChangeSuggestions"
    public static let showDesksKey = "usage.showDesksSection"
    public static let showVerdictKey = "usage.showVerdictHeader"
    public static let iconReflectsKey = "usage.menuBarIconReflectsLayout"
    private static let discoveryKey = "tilekitDidShowDiscovery_0_10"

    public static func onboardingCompleted(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: onboardingKey)
    }

    public static func needsOnboarding(defaults: UserDefaults = .standard) -> Bool {
        if onboardingCompleted(defaults: defaults) { return false }
        // Existing install: discovery already shown, or placement migration already ran.
        if defaults.bool(forKey: discoveryKey)
            || defaults.object(forKey: "placement.legacySnapsMigrated.v1") != nil
            || defaults.object(forKey: "placement.menuSemantics.v2") != nil
        {
            defaults.set(true, forKey: onboardingKey)
            // Seed observed defaults from current flags so derive works.
            seedMissingPresentationDefaults(defaults: defaults)
            return false
        }
        return true
    }

    public static func completeOnboarding(
        with preset: UsagePreset,
        defaults: UserDefaults = .standard
    ) {
        apply(preset, defaults: defaults)
        defaults.set(true, forKey: onboardingKey)
        defaults.set(true, forKey: discoveryKey)
    }

    public static func apply(_ preset: UsagePreset, defaults: UserDefaults = .standard) {
        let snap = preset.snapshot
        defaults.set(snap.daemonWanted, forKey: daemonWantedKey)
        WheelHoldSettings.setEnabled(snap.wheelHoldEnabled, defaults: defaults)
        PlacementWheelHoldSettings.setEnabled(snap.placementWheelHoldEnabled, defaults: defaults)
        PlacementBindingStore.setShowInMenu(snap.showPlacementInMenu, defaults: defaults)
        for action in PlacementAction.positioningCases {
            PlacementBindingStore.setEnabled(action, snap.placementShortcutsEnabled, defaults: defaults)
        }
        // Paving never has chords — clear any stale enables.
        for action in PlacementAction.pavingCases {
            PlacementBindingStore.setEnabled(action, false, defaults: defaults)
        }
        defaults.set(snap.placeMenuStyle.rawValue, forKey: placeMenuStyleKey)
        defaults.set(snap.showPaveMenu, forKey: showPaveMenuKey)
        defaults.set(snap.showChangeSuggestions, forKey: showChangeKey)
        defaults.set(snap.showDesksSection, forKey: showDesksKey)
        defaults.set(snap.showVerdictHeader, forKey: showVerdictKey)
        defaults.set(snap.menuBarIconReflectsLayout, forKey: iconReflectsKey)
    }

    public static func daemonWanted(defaults: UserDefaults = .standard) -> Bool {
        if defaults.object(forKey: daemonWantedKey) == nil { return true }
        return defaults.bool(forKey: daemonWantedKey)
    }

    public static func placeMenuStyle(defaults: UserDefaults = .standard) -> PlaceMenuStyle {
        if let raw = defaults.string(forKey: placeMenuStyleKey),
           let style = PlaceMenuStyle(rawValue: raw)
        {
            return style
        }
        return .submenu
    }

    public static func showPaveMenu(defaults: UserDefaults = .standard) -> Bool {
        if defaults.object(forKey: showPaveMenuKey) == nil { return true }
        return defaults.bool(forKey: showPaveMenuKey)
    }

    public static func showChangeSuggestions(defaults: UserDefaults = .standard) -> Bool {
        if defaults.object(forKey: showChangeKey) == nil { return true }
        return defaults.bool(forKey: showChangeKey)
    }

    public static func showDesksSection(defaults: UserDefaults = .standard) -> Bool {
        if defaults.object(forKey: showDesksKey) == nil { return true }
        return defaults.bool(forKey: showDesksKey)
    }

    public static func showVerdictHeader(defaults: UserDefaults = .standard) -> Bool {
        if defaults.object(forKey: showVerdictKey) == nil { return true }
        return defaults.bool(forKey: showVerdictKey)
    }

    public static func menuBarIconReflectsLayout(defaults: UserDefaults = .standard) -> Bool {
        if defaults.object(forKey: iconReflectsKey) == nil { return true }
        return defaults.bool(forKey: iconReflectsKey)
    }

    public static func observe(defaults: UserDefaults = .standard) -> UsageObservedState {
        seedMissingPresentationDefaults(defaults: defaults)
        return UsageObservedState(
            daemonWanted: daemonWanted(defaults: defaults),
            placementShortcutsEnabled: PlacementBindingStore.anyPositioningEnabled(defaults: defaults),
            wheelHoldEnabled: WheelHoldSettings.isEnabled(defaults: defaults),
            placementWheelHoldEnabled: PlacementWheelHoldSettings.isEnabled(defaults: defaults),
            showPlacementInMenu: PlacementBindingStore.showInMenu(defaults: defaults),
            placeMenuStyle: placeMenuStyle(defaults: defaults),
            showPaveMenu: showPaveMenu(defaults: defaults),
            showChangeSuggestions: showChangeSuggestions(defaults: defaults),
            showDesksSection: showDesksSection(defaults: defaults),
            showVerdictHeader: showVerdictHeader(defaults: defaults),
            menuBarIconReflectsLayout: menuBarIconReflectsLayout(defaults: defaults)
        )
    }

    public static func derivedPreset(defaults: UserDefaults = .standard) -> UsagePreset {
        UsagePreset.derive(from: observe(defaults: defaults))
    }

    /// Fill presentation keys once so existing installs derive "both-like" rather than custom noise.
    private static func seedMissingPresentationDefaults(defaults: UserDefaults) {
        if defaults.object(forKey: daemonWantedKey) == nil {
            defaults.set(true, forKey: daemonWantedKey)
        }
        if defaults.object(forKey: placeMenuStyleKey) == nil {
            let style: PlaceMenuStyle =
                PlacementBindingStore.showInMenu(defaults: defaults) ? .submenu : .hidden
            defaults.set(style.rawValue, forKey: placeMenuStyleKey)
        }
        if defaults.object(forKey: showPaveMenuKey) == nil {
            defaults.set(true, forKey: showPaveMenuKey)
        }
        if defaults.object(forKey: showChangeKey) == nil {
            defaults.set(true, forKey: showChangeKey)
        }
        if defaults.object(forKey: showDesksKey) == nil {
            defaults.set(true, forKey: showDesksKey)
        }
        if defaults.object(forKey: showVerdictKey) == nil {
            defaults.set(true, forKey: showVerdictKey)
        }
        if defaults.object(forKey: iconReflectsKey) == nil {
            defaults.set(true, forKey: iconReflectsKey)
        }
    }
}
