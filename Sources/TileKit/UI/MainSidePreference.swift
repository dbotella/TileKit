import Foundation

/// Preferred edge for the primary pane (Settings → Main window).
public enum MainSidePreference: String, CaseIterable, Sendable, Codable, Identifiable {
    case left
    case right
    case top
    case bottom
    case auto

    public var id: String { rawValue }

    public static let defaultsKey = "tiling.mainSidePreference"

    public static func current(defaults: UserDefaults = .standard) -> MainSidePreference {
        guard let raw = defaults.string(forKey: defaultsKey),
              let value = MainSidePreference(rawValue: raw)
        else { return .auto }
        return value
    }

    public static func set(_ value: MainSidePreference, defaults: UserDefaults = .standard) {
        defaults.set(value.rawValue, forKey: defaultsKey)
    }

    /// Landscape / square → left; portrait → top.
    public func resolvedEdge(aspectWidthOverHeight: Double) -> LayoutEdge {
        switch self {
        case .left: return .left
        case .right: return .right
        case .top: return .top
        case .bottom: return .bottom
        case .auto:
            return aspectWidthOverHeight >= 1.0 ? .left : .top
        }
    }

    public func displayName(language: TileKitLanguage = AppLanguageStore.resolved()) -> String {
        switch (self, language) {
        case (.left, .french): return "Gauche"
        case (.right, .french): return "Droite"
        case (.top, .french): return "Haut"
        case (.bottom, .french): return "Bas"
        case (.auto, .french): return "Auto"
        case (.left, .english): return "Left"
        case (.right, .english): return "Right"
        case (.top, .english): return "Top"
        case (.bottom, .english): return "Bottom"
        case (.auto, .english): return "Auto"
        case (.left, .spanish): return "Izquierda"
        case (.right, .spanish): return "Derecha"
        case (.top, .spanish): return "Arriba"
        case (.bottom, .spanish): return "Abajo"
        case (.auto, .spanish): return "Auto"
        case (.left, .portuguese): return "Esquerda"
        case (.right, .portuguese): return "Direita"
        case (.top, .portuguese): return "Cima"
        case (.bottom, .portuguese): return "Baixo"
        case (.auto, .portuguese): return "Auto"
        }
    }
}

/// Menu / selector / advisor filtering for the preferred main edge.
public enum MainSideCatalog {
    /// Compact menu rows: preferred ½ + ⅔ (when they exist) + center.
    public static func menuMainStackKinds(edge: LayoutEdge) -> [LayoutKind] {
        switch edge {
        case .left: return [.halfLeft, .twoThirdsLeft, .centerMain]
        case .right: return [.halfRight, .twoThirdsRight, .centerMain]
        case .top: return [.mainTop, .centerMain]
        case .bottom: return [.mainBottom, .centerMain]
        }
    }

    /// Full selector Main + stack, preferred edge first.
    public static func selectorMainStackKinds(edge: LayoutEdge) -> [LayoutKind] {
        let preferred = menuMainStackKinds(edge: edge)
        let rest: [LayoutKind] = [
            .halfLeft, .twoThirdsLeft, .halfRight, .twoThirdsRight, .centerMain,
            .mainTop, .mainBottom, .sidebarLeft, .sidebarRight, .topBanner,
        ]
        var seen = Set<LayoutKind>()
        var ordered: [LayoutKind] = []
        for kind in preferred + rest {
            guard seen.insert(kind).inserted else { continue }
            ordered.append(kind)
        }
        return ordered
    }

    public static func flipped(_ edge: LayoutEdge) -> LayoutEdge {
        switch edge {
        case .left: return .right
        case .right: return .left
        case .top: return .bottom
        case .bottom: return .top
        }
    }

    /// Keep non-main structures; for `.main`, keep only the preferred edge.
    public static func filterMainIntents(_ intents: [LayoutIntent], edge: LayoutEdge) -> [LayoutIntent] {
        intents.filter { intent in
            switch intent.structure {
            case .main:
                return intent.edge == edge
            default:
                return true
            }
        }
    }
}
