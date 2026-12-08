import Foundation

/// On-screen wheel key labels for a keyboard disposition.
/// Physical bindings stay ANSI W/A/S/D keycodes; only glyphs change.
public enum KeyboardDisposition: String, CaseIterable, Codable, Sendable, Identifiable {
    /// Follow live TIS layout; fall back to the UI language default.
    case auto
    /// French AZERTY — Z Q S D
    case azertyFR
    /// Belgian AZERTY — same home glyphs for the wheel
    case azertyBE
    /// Canadian French (CSA) — QWERTY positions for W/A/S/D
    case qwertyCA
    /// US QWERTY — W A S D
    case qwertyUS
    /// UK QWERTY — W A S D
    case qwertyUK
    /// German/Swiss QWERTZ — W A S D on those physical keys
    case qwertz

    public var id: String { rawValue }

    public var chrome: WheelKeyChrome {
        switch self {
        case .auto:
            return AppLanguageStore.resolved().keyboardChrome
        case .azertyFR, .azertyBE:
            return .azerty
        case .qwertyCA, .qwertyUS, .qwertyUK, .qwertz:
            return .qwerty
        }
    }

    public var homeRow: String { chrome.homeRow }

    public var displayName: String {
        switch self {
        case .auto: return L10n.t(.keyboardAuto)
        case .azertyFR: return L10n.t(.keyboardAzertyFR)
        case .azertyBE: return L10n.t(.keyboardAzertyBE)
        case .qwertyCA: return L10n.t(.keyboardQwertyCA)
        case .qwertyUS: return L10n.t(.keyboardQwertyUS)
        case .qwertyUK: return L10n.t(.keyboardQwertyUK)
        case .qwertz: return L10n.t(.keyboardQwertz)
        }
    }

    public var detail: String {
        switch self {
        case .auto: return L10n.t(.keyboardAutoDetail)
        case .azertyFR, .azertyBE:
            return "ZQSD"
        case .qwertyCA, .qwertyUS, .qwertyUK, .qwertz:
            return "WASD"
        }
    }

    /// All dispositions, ordered with language-local layouts first.
    public static func offered(for language: TileKitLanguage) -> [KeyboardDisposition] {
        switch language {
        case .french:
            return [.auto, .azertyFR, .azertyBE, .qwertyCA, .qwertyUS, .qwertyUK, .qwertz]
        case .english, .spanish, .portuguese:
            return [.auto, .qwertyUS, .qwertyUK, .qwertz, .azertyFR, .azertyBE, .qwertyCA]
        }
    }

    /// Concrete chrome for preview (Auto uses language default).
    public func previewChrome(language: TileKitLanguage) -> WheelKeyChrome {
        switch self {
        case .auto:
            return language.keyboardChrome
        case .azertyFR, .azertyBE, .qwertyCA, .qwertyUS, .qwertyUK, .qwertz:
            return chrome
        }
    }
}

public enum KeyboardDispositionStore {
    public static let defaultsKey = "keyboardDisposition.v1"

    public static func load() -> KeyboardDisposition {
        guard let raw = UserDefaults.standard.string(forKey: defaultsKey),
              let value = KeyboardDisposition(rawValue: raw)
        else {
            return .auto
        }
        return value
    }

    public static func save(_ disposition: KeyboardDisposition) {
        UserDefaults.standard.set(disposition.rawValue, forKey: defaultsKey)
    }

    /// Resolve chrome for the wheel / shortcut catalog.
    public static func resolvedChrome(
        disposition: KeyboardDisposition = load(),
        language: TileKitLanguage = AppLanguageStore.resolved(),
        liveFromTIS: WheelKeyChrome? = nil
    ) -> WheelKeyChrome {
        switch disposition {
        case .auto:
            return liveFromTIS ?? language.keyboardChrome
        case .azertyFR, .azertyBE, .qwertyCA, .qwertyUS, .qwertyUK, .qwertz:
            return disposition.chrome
        }
    }
}
