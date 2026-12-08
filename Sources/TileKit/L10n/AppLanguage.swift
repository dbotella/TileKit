import Foundation

/// User preference for UI language (FR / EN / ES / PT).
public enum AppLanguagePreference: String, CaseIterable, Codable, Sendable, Identifiable {
    case system
    case french
    case english
    case spanish
    case portuguese

    public var id: String { rawValue }

    /// Prefs shown in Settings (complete catalogs only).
    public static var choosable: [AppLanguagePreference] {
        [.system, .french, .english, .spanish, .portuguese]
    }

    public var displayName: String {
        switch self {
        case .system:
            return L10n.t(.languageSystem)
        case .french: return "Français"
        case .english: return "English"
        case .spanish: return "Español"
        case .portuguese: return "Português"
        }
    }
}

extension LayoutKind {
    public var localizedName: L10nKey {
        switch self {
        case .bsp: return .layoutBSP
        case .grid: return .layoutGrid
        case .columns: return .layoutColumns
        case .rows: return .layoutRows
        case .thirds: return .layoutThirds
        case .quarters: return .layoutQuarters
        case .quartersRight: return .layoutQuartersRight
        case .halfLeft: return .layoutHalfLeft
        case .halfRight: return .layoutHalfRight
        case .twoThirdsLeft: return .layoutTwoThirdsLeft
        case .twoThirdsRight: return .layoutTwoThirdsRight
        case .mainLeft: return .layoutMainLeft
        case .mainRight: return .layoutMainRight
        case .mainTop: return .layoutMainTop
        case .mainBottom: return .layoutMainBottom
        case .centerMain: return .layoutCenterMain
        case .sidebarLeft: return .layoutSidebarLeft
        case .sidebarRight: return .layoutSidebarRight
        case .topBanner: return .layoutTopBanner
        case .stack: return .layoutStack
        case .monocle: return .layoutMonocle
        case .float: return .layoutFloat
        case .unmanaged: return .layoutUnmanaged
        }
    }
}

/// Resolved UI + keyboard-locale pair.
public enum TileKitLanguage: String, CaseIterable, Sendable, Equatable {
    case french
    case english
    case spanish
    case portuguese

    /// Default keyboard chrome for this language when TIS is unavailable.
    public var keyboardChrome: WheelKeyChrome {
        switch self {
        case .french: return .azerty
        case .english, .spanish, .portuguese: return .qwerty
        }
    }

    public var bcp47: String {
        switch self {
        case .french: return "fr"
        case .english: return "en"
        case .spanish: return "es"
        case .portuguese: return "pt"
        }
    }

    public var displayName: String {
        switch self {
        case .french: return "Français"
        case .english: return "English"
        case .spanish: return "Español"
        case .portuguese: return "Português"
        }
    }
}

public enum AppLanguageStore {
    public static let defaultsKey = "appLanguage.v1"

    public static func load() -> AppLanguagePreference {
        guard let raw = UserDefaults.standard.string(forKey: defaultsKey),
              let value = AppLanguagePreference(rawValue: raw)
        else {
            return .system
        }
        return value
    }

    public static func save(_ preference: AppLanguagePreference) {
        UserDefaults.standard.set(preference.rawValue, forKey: defaultsKey)
    }

    public static func resolved(
        preference: AppLanguagePreference = load(),
        preferredLanguages: [String] = Locale.preferredLanguages
    ) -> TileKitLanguage {
        switch preference {
        case .french: return .french
        case .english: return .english
        case .spanish: return .spanish
        case .portuguese: return .portuguese
        case .system:
            let primary = preferredLanguages.first?.lowercased() ?? "en"
            if primary.hasPrefix("fr") { return .french }
            if primary.hasPrefix("es") { return .spanish }
            if primary.hasPrefix("pt") { return .portuguese }
            return .english
        }
    }
}
