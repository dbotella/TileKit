import AppKit
import Foundation
import SwiftUI

/// Wheel / preview appearance presets (0.18.1 + terra 0.19 + vision 0.20).
public enum WheelThemePreset: String, CaseIterable, Codable, Sendable, Identifiable {
    case system
    case darkOpaque
    case lightOpaque
    case highContrast
    /// Deutéranopie / deutéranomalie (déficit rouge-vert le plus courant). Raw `colorblind` kept for prefs.
    case colorblind
    /// Protanopie / protanomalie (déficit rouge-vert, rouges très sombres).
    case protanopia
    /// Tritanopie / tritanomalie (déficit bleu-jaune).
    case tritanopia
    /// Achromatopsie / monochromatisme — nuances de gris + fort contraste de luminance.
    case achromatopsia
    /// Catppuccin Mocha (souvent écrit « cappuccino »).
    case catppuccin
    /// Community Material Theme Ocean.
    case material
    case dracula

    public var id: String { rawValue }

    /// Presets aimed at colour-vision deficiencies (not decorative palettes).
    public static var visionAccessible: [WheelThemePreset] {
        [.colorblind, .protanopia, .tritanopia, .achromatopsia]
    }

    public static var general: [WheelThemePreset] {
        [.system, .darkOpaque, .lightOpaque, .highContrast, .catppuccin, .material, .dracula]
    }

    public var displayName: String {
        displayName(language: AppLanguageStore.resolved())
    }

    public func displayName(language: TileKitLanguage) -> String {
        switch self {
        case .system: return L10n.t(.themeSystem, language: language)
        case .darkOpaque: return L10n.t(.themeDarkOpaque, language: language)
        case .lightOpaque: return L10n.t(.themeLightOpaque, language: language)
        case .highContrast: return L10n.t(.themeHighContrast, language: language)
        case .colorblind: return L10n.t(.themeColorblind, language: language)
        case .protanopia: return L10n.t(.themeProtanopia, language: language)
        case .tritanopia: return L10n.t(.themeTritanopia, language: language)
        case .achromatopsia: return L10n.t(.themeAchromatopsia, language: language)
        case .catppuccin: return L10n.t(.themeCatppuccin, language: language)
        case .material: return L10n.t(.themeMaterial, language: language)
        case .dracula: return L10n.t(.themeDracula, language: language)
        }
    }

    public var detail: String {
        detail(language: AppLanguageStore.resolved())
    }

    public func detail(language: TileKitLanguage) -> String {
        switch self {
        case .system: return L10n.t(.themeSystemDetail, language: language)
        case .darkOpaque: return L10n.t(.themeDarkOpaqueDetail, language: language)
        case .lightOpaque: return L10n.t(.themeLightOpaqueDetail, language: language)
        case .highContrast: return L10n.t(.themeHighContrastDetail, language: language)
        case .colorblind: return L10n.t(.themeColorblindDetail, language: language)
        case .protanopia: return L10n.t(.themeProtanopiaDetail, language: language)
        case .tritanopia: return L10n.t(.themeTritanopiaDetail, language: language)
        case .achromatopsia: return L10n.t(.themeAchromatopsiaDetail, language: language)
        case .catppuccin: return L10n.t(.themeCatppuccinDetail, language: language)
        case .material: return L10n.t(.themeMaterialDetail, language: language)
        case .dracula: return L10n.t(.themeDraculaDetail, language: language)
        }
    }
}

/// Persisted user choice. Opacities are clamped on resolve.
public struct WheelThemeSettings: Equatable, Sendable, Codable {
    public var preset: WheelThemePreset
    /// Backplate opacity 0.6…1.0 (cannot fall back to unreadable ultra-thin).
    public var backplateOpacity: Double
    /// Preview tile fill opacity 0.12…0.55.
    public var previewOpacity: Double

    public static let `default` = WheelThemeSettings(
        preset: .system,
        backplateOpacity: 0.85,
        previewOpacity: 0.28
    )

    public init(
        preset: WheelThemePreset = .system,
        backplateOpacity: Double = 0.85,
        previewOpacity: Double = 0.28
    ) {
        self.preset = preset
        self.backplateOpacity = Self.clampBackplate(backplateOpacity)
        self.previewOpacity = Self.clampPreview(previewOpacity)
    }

    public static func clampBackplate(_ value: Double) -> Double {
        min(1.0, max(0.6, value))
    }

    public static func clampPreview(_ value: Double) -> Double {
        min(0.55, max(0.12, value))
    }
}

public enum WheelBackplateKind: Equatable, Sendable {
    case regularMaterial
    case solid
}

/// Resolved tokens for HUD + preview — never multiply opacities on top of these fills.
public struct WheelTheme: Equatable, Sendable {
    public var preset: WheelThemePreset
    public var backplateKind: WheelBackplateKind
    public var backplateOpacity: Double
    public var backplateSolid: Color
    public var petalIdle: Color
    public var petalSelected: Color
    public var petalAccentRight: Color
    public var petalAccentBottom: Color
    public var petalAccentLeft: Color
    public var petalAccentTop: Color
    public var stroke: Color
    public var strokeSelected: Color
    public var strokeWidth: CGFloat
    public var strokeWidthSelected: CGFloat
    public var text: Color
    public var textSecondary: Color
    public var selection: Color
    public var recommendMark: Color
    public var chipIdleFill: Color
    public var chipSelectedFill: Color
    public var keyCapFill: Color
    public var keyCapStroke: Color
    public var pointerGlow: Color
    public var previewFill: NSColor
    public var previewStroke: NSColor
    public var previewMainFill: NSColor
    public var previewMainStroke: NSColor
    public var previewLabelBackground: NSColor
    public var previewLabelText: NSColor
    public var previewOpacity: Double

    public func petalAccent(for sector: LayoutWheelSector) -> Color {
        switch sector {
        case .right: return petalAccentRight
        case .bottom: return petalAccentBottom
        case .left: return petalAccentLeft
        case .top: return petalAccentTop
        case .center: return petalIdle
        }
    }
}

@MainActor
public enum WheelThemeStore {
    public static let defaultsKey = "wheelThemeSettings.v1"

    public static func load() -> WheelThemeSettings {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey),
              let decoded = try? JSONDecoder().decode(WheelThemeSettings.self, from: data)
        else {
            return .default
        }
        return WheelThemeSettings(
            preset: decoded.preset,
            backplateOpacity: decoded.backplateOpacity,
            previewOpacity: decoded.previewOpacity
        )
    }

    public static func save(_ settings: WheelThemeSettings) {
        let clamped = WheelThemeSettings(
            preset: settings.preset,
            backplateOpacity: settings.backplateOpacity,
            previewOpacity: settings.previewOpacity
        )
        if let data = try? JSONEncoder().encode(clamped) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
    }

    public static func resolved(
        settings: WheelThemeSettings = load(),
        reduceTransparency: Bool = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency,
        increaseContrast: Bool = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
    ) -> WheelTheme {
        WheelThemeResolver.resolve(
            settings: settings,
            reduceTransparency: reduceTransparency,
            increaseContrast: increaseContrast
        )
    }
}

public enum WheelThemeResolver {
    public static func resolve(
        settings: WheelThemeSettings,
        reduceTransparency: Bool,
        increaseContrast: Bool
    ) -> WheelTheme {
        var preset = settings.preset
        if increaseContrast {
            preset = .highContrast
        }
        var backplateOpacity = WheelThemeSettings.clampBackplate(settings.backplateOpacity)
        var previewOpacity = WheelThemeSettings.clampPreview(settings.previewOpacity)
        var backplateKind: WheelBackplateKind = (preset == .system) ? .regularMaterial : .solid

        if reduceTransparency {
            backplateOpacity = 1.0
            backplateKind = .solid
            previewOpacity = max(previewOpacity, 0.32)
        }
        if increaseContrast {
            backplateOpacity = 1.0
            backplateKind = .solid
            previewOpacity = max(previewOpacity, 0.36)
        }

        switch preset {
        case .system:
            return system(
                backplateKind: backplateKind,
                backplateOpacity: backplateOpacity,
                previewOpacity: previewOpacity
            )
        case .darkOpaque:
            return darkOpaque(backplateOpacity: backplateOpacity, previewOpacity: previewOpacity)
        case .lightOpaque:
            return lightOpaque(backplateOpacity: backplateOpacity, previewOpacity: previewOpacity)
        case .highContrast:
            return highContrast(previewOpacity: previewOpacity)
        case .colorblind:
            return deuteranopia(
                backplateKind: backplateKind,
                backplateOpacity: backplateOpacity,
                previewOpacity: previewOpacity
            )
        case .protanopia:
            return protanopia(
                backplateKind: backplateKind,
                backplateOpacity: backplateOpacity,
                previewOpacity: previewOpacity
            )
        case .tritanopia:
            return tritanopia(
                backplateKind: backplateKind,
                backplateOpacity: backplateOpacity,
                previewOpacity: previewOpacity
            )
        case .achromatopsia:
            return achromatopsia(previewOpacity: previewOpacity)
        case .catppuccin:
            return catppuccin(backplateOpacity: backplateOpacity, previewOpacity: previewOpacity)
        case .material:
            return material(backplateOpacity: backplateOpacity, previewOpacity: previewOpacity)
        case .dracula:
            return dracula(backplateOpacity: backplateOpacity, previewOpacity: previewOpacity)
        }
    }

    /// sRGB 0…255 → SwiftUI Color.
    private static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color {
        Color(red: r / 255, green: g / 255, blue: b / 255)
    }

    private static func nsRGB(_ r: Double, _ g: Double, _ b: Double, alpha: Double) -> NSColor {
        NSColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: alpha)
    }

    private static func system(
        backplateKind: WheelBackplateKind,
        backplateOpacity: Double,
        previewOpacity: Double
    ) -> WheelTheme {
        WheelTheme(
            preset: .system,
            backplateKind: backplateKind,
            backplateOpacity: backplateOpacity,
            backplateSolid: Color(nsColor: .windowBackgroundColor),
            petalIdle: Color.primary.opacity(0.52),
            petalSelected: Color.accentColor.opacity(0.72),
            petalAccentRight: Color(red: 0.35, green: 0.55, blue: 0.85).opacity(0.55),
            petalAccentBottom: Color(red: 0.40, green: 0.68, blue: 0.50).opacity(0.55),
            petalAccentLeft: Color(red: 0.82, green: 0.55, blue: 0.38).opacity(0.55),
            petalAccentTop: Color(red: 0.65, green: 0.48, blue: 0.78).opacity(0.55),
            stroke: Color.primary.opacity(0.35),
            strokeSelected: Color.accentColor,
            strokeWidth: 1.5,
            strokeWidthSelected: 3,
            text: Color.primary,
            textSecondary: Color.secondary,
            selection: Color.accentColor,
            recommendMark: Color.yellow.opacity(0.95),
            chipIdleFill: Color.primary.opacity(0.12),
            chipSelectedFill: Color.accentColor.opacity(0.28),
            keyCapFill: Color(nsColor: .controlBackgroundColor),
            keyCapStroke: Color.primary.opacity(0.25),
            pointerGlow: Color.accentColor.opacity(0.4),
            previewFill: NSColor.systemTeal.withAlphaComponent(previewOpacity * 0.7),
            previewStroke: NSColor.systemTeal.withAlphaComponent(0.95),
            previewMainFill: NSColor.controlAccentColor.withAlphaComponent(previewOpacity),
            previewMainStroke: NSColor.controlAccentColor.withAlphaComponent(0.95),
            previewLabelBackground: NSColor.labelColor.withAlphaComponent(0.78),
            previewLabelText: NSColor.textBackgroundColor,
            previewOpacity: previewOpacity
        )
    }

    private static func darkOpaque(backplateOpacity: Double, previewOpacity: Double) -> WheelTheme {
        let selection = Color(red: 1.0, green: 0.62, blue: 0.22)
        return WheelTheme(
            preset: .darkOpaque,
            backplateKind: .solid,
            backplateOpacity: backplateOpacity,
            backplateSolid: Color.black,
            petalIdle: Color.white.opacity(0.38),
            petalSelected: selection.opacity(0.85),
            petalAccentRight: Color(red: 0.45, green: 0.65, blue: 0.95).opacity(0.5),
            petalAccentBottom: Color(red: 0.45, green: 0.80, blue: 0.55).opacity(0.5),
            petalAccentLeft: Color(red: 0.95, green: 0.60, blue: 0.40).opacity(0.5),
            petalAccentTop: Color(red: 0.75, green: 0.55, blue: 0.95).opacity(0.5),
            stroke: Color.white.opacity(0.45),
            strokeSelected: Color.white,
            strokeWidth: 1.5,
            strokeWidthSelected: 3,
            text: Color.white,
            textSecondary: Color.white.opacity(0.72),
            selection: selection,
            recommendMark: Color.yellow,
            chipIdleFill: Color.white.opacity(0.14),
            chipSelectedFill: selection.opacity(0.35),
            keyCapFill: Color.white.opacity(0.92),
            keyCapStroke: Color.black.opacity(0.35),
            pointerGlow: selection.opacity(0.45),
            previewFill: NSColor.systemTeal.withAlphaComponent(previewOpacity * 0.75),
            previewStroke: NSColor.systemTeal.withAlphaComponent(0.95),
            previewMainFill: NSColor.systemOrange.withAlphaComponent(previewOpacity),
            previewMainStroke: NSColor.systemOrange.withAlphaComponent(0.95),
            previewLabelBackground: NSColor.black.withAlphaComponent(0.82),
            previewLabelText: .white,
            previewOpacity: previewOpacity
        )
    }

    private static func lightOpaque(backplateOpacity: Double, previewOpacity: Double) -> WheelTheme {
        let selection = Color(red: 0.85, green: 0.35, blue: 0.05)
        return WheelTheme(
            preset: .lightOpaque,
            backplateKind: .solid,
            backplateOpacity: backplateOpacity,
            backplateSolid: Color(red: 0.96, green: 0.96, blue: 0.97),
            petalIdle: Color.black.opacity(0.45),
            petalSelected: selection.opacity(0.78),
            petalAccentRight: Color(red: 0.25, green: 0.45, blue: 0.75).opacity(0.42),
            petalAccentBottom: Color(red: 0.20, green: 0.55, blue: 0.35).opacity(0.42),
            petalAccentLeft: Color(red: 0.80, green: 0.40, blue: 0.15).opacity(0.42),
            petalAccentTop: Color(red: 0.50, green: 0.30, blue: 0.70).opacity(0.42),
            stroke: Color.black.opacity(0.35),
            strokeSelected: selection,
            strokeWidth: 1.5,
            strokeWidthSelected: 3,
            text: Color.black.opacity(0.92),
            textSecondary: Color.black.opacity(0.55),
            selection: selection,
            recommendMark: Color(red: 0.75, green: 0.55, blue: 0.0),
            chipIdleFill: Color.black.opacity(0.08),
            chipSelectedFill: selection.opacity(0.22),
            keyCapFill: Color.white,
            keyCapStroke: Color.black.opacity(0.28),
            pointerGlow: selection.opacity(0.4),
            previewFill: NSColor.systemTeal.withAlphaComponent(previewOpacity * 0.7),
            previewStroke: NSColor.systemTeal.withAlphaComponent(0.95),
            previewMainFill: NSColor.systemOrange.withAlphaComponent(previewOpacity),
            previewMainStroke: NSColor.systemOrange.withAlphaComponent(0.95),
            previewLabelBackground: NSColor.white.withAlphaComponent(0.92),
            previewLabelText: .labelColor,
            previewOpacity: previewOpacity
        )
    }

    private static func highContrast(previewOpacity: Double) -> WheelTheme {
        WheelTheme(
            preset: .highContrast,
            backplateKind: .solid,
            backplateOpacity: 1.0,
            backplateSolid: Color.black,
            petalIdle: Color.white.opacity(0.40),
            petalSelected: Color.white,
            petalAccentRight: Color.white.opacity(0.35),
            petalAccentBottom: Color.white.opacity(0.35),
            petalAccentLeft: Color.white.opacity(0.35),
            petalAccentTop: Color.white.opacity(0.35),
            stroke: Color.white,
            strokeSelected: Color.yellow,
            strokeWidth: 2,
            strokeWidthSelected: 4,
            text: Color.white,
            textSecondary: Color.white.opacity(0.85),
            selection: Color.yellow,
            recommendMark: Color.yellow,
            chipIdleFill: Color.white.opacity(0.2),
            chipSelectedFill: Color.yellow.opacity(0.35),
            keyCapFill: Color.white,
            keyCapStroke: Color.black,
            pointerGlow: Color.yellow.opacity(0.55),
            previewFill: NSColor.white.withAlphaComponent(previewOpacity * 0.55),
            previewStroke: NSColor.white,
            previewMainFill: NSColor.systemYellow.withAlphaComponent(previewOpacity),
            previewMainStroke: NSColor.systemYellow,
            previewLabelBackground: NSColor.black,
            previewLabelText: .white,
            previewOpacity: previewOpacity
        )
    }

    /// Deutéranopie / deutéranomalie — bleu + jaune (pas de rouge vs vert).
    private static func deuteranopia(
        backplateKind: WheelBackplateKind,
        backplateOpacity: Double,
        previewOpacity: Double
    ) -> WheelTheme {
        let selection = Color(red: 0.12, green: 0.42, blue: 0.92)
        let recommend = Color(red: 0.98, green: 0.78, blue: 0.12)
        let orange = Color(red: 0.95, green: 0.55, blue: 0.12)
        return WheelTheme(
            preset: .colorblind,
            backplateKind: backplateKind == .regularMaterial ? .regularMaterial : .solid,
            backplateOpacity: backplateOpacity,
            backplateSolid: Color(nsColor: .windowBackgroundColor),
            petalIdle: Color.primary.opacity(0.52),
            petalSelected: selection.opacity(0.78),
            petalAccentRight: selection.opacity(0.55),
            petalAccentBottom: Color.primary.opacity(0.35),
            petalAccentLeft: orange.opacity(0.55),
            petalAccentTop: recommend.opacity(0.50),
            stroke: Color.primary.opacity(0.4),
            strokeSelected: selection,
            strokeWidth: 1.5,
            strokeWidthSelected: 3.5,
            text: Color.primary,
            textSecondary: Color.secondary,
            selection: selection,
            recommendMark: recommend,
            chipIdleFill: Color.primary.opacity(0.12),
            chipSelectedFill: selection.opacity(0.28),
            keyCapFill: Color(nsColor: .controlBackgroundColor),
            keyCapStroke: Color.primary.opacity(0.3),
            pointerGlow: selection.opacity(0.45),
            previewFill: NSColor.systemGray.withAlphaComponent(previewOpacity * 0.7),
            previewStroke: NSColor.systemBlue.withAlphaComponent(0.9),
            previewMainFill: NSColor.systemBlue.withAlphaComponent(previewOpacity),
            previewMainStroke: NSColor.systemYellow.withAlphaComponent(0.95),
            previewLabelBackground: NSColor.labelColor.withAlphaComponent(0.8),
            previewLabelText: NSColor.textBackgroundColor,
            previewOpacity: previewOpacity
        )
    }

    /// Protanopie / protanomalie — cyan + jaune ; éviter les rouges sombres (souvent noirs).
    private static func protanopia(
        backplateKind: WheelBackplateKind,
        backplateOpacity: Double,
        previewOpacity: Double
    ) -> WheelTheme {
        let selection = Color(red: 0.05, green: 0.72, blue: 0.88)
        let recommend = Color(red: 1.0, green: 0.86, blue: 0.20)
        let violet = Color(red: 0.55, green: 0.45, blue: 0.95)
        return WheelTheme(
            preset: .protanopia,
            backplateKind: backplateKind == .regularMaterial ? .regularMaterial : .solid,
            backplateOpacity: backplateOpacity,
            backplateSolid: Color(nsColor: .windowBackgroundColor),
            petalIdle: Color.primary.opacity(0.52),
            petalSelected: selection.opacity(0.78),
            petalAccentRight: selection.opacity(0.55),
            petalAccentBottom: Color.primary.opacity(0.35),
            petalAccentLeft: violet.opacity(0.55),
            petalAccentTop: recommend.opacity(0.50),
            stroke: Color.primary.opacity(0.4),
            strokeSelected: selection,
            strokeWidth: 1.5,
            strokeWidthSelected: 3.5,
            text: Color.primary,
            textSecondary: Color.secondary,
            selection: selection,
            recommendMark: recommend,
            chipIdleFill: Color.primary.opacity(0.12),
            chipSelectedFill: selection.opacity(0.28),
            keyCapFill: Color(nsColor: .controlBackgroundColor),
            keyCapStroke: Color.primary.opacity(0.3),
            pointerGlow: selection.opacity(0.45),
            previewFill: NSColor.systemTeal.withAlphaComponent(previewOpacity * 0.7),
            previewStroke: NSColor.systemTeal.withAlphaComponent(0.95),
            previewMainFill: NSColor.systemYellow.withAlphaComponent(previewOpacity),
            previewMainStroke: NSColor.systemYellow.withAlphaComponent(0.95),
            previewLabelBackground: NSColor.labelColor.withAlphaComponent(0.8),
            previewLabelText: NSColor.textBackgroundColor,
            previewOpacity: previewOpacity
        )
    }

    /// Tritanopie / tritanomalie — magenta + vert (éviter bleu vs jaune).
    private static func tritanopia(
        backplateKind: WheelBackplateKind,
        backplateOpacity: Double,
        previewOpacity: Double
    ) -> WheelTheme {
        let selection = Color(red: 0.92, green: 0.20, blue: 0.55)
        let recommend = Color(red: 0.15, green: 0.72, blue: 0.35)
        let coral = Color(red: 0.95, green: 0.40, blue: 0.30)
        return WheelTheme(
            preset: .tritanopia,
            backplateKind: backplateKind == .regularMaterial ? .regularMaterial : .solid,
            backplateOpacity: backplateOpacity,
            backplateSolid: Color(nsColor: .windowBackgroundColor),
            petalIdle: Color.primary.opacity(0.52),
            petalSelected: selection.opacity(0.78),
            petalAccentRight: coral.opacity(0.55),
            petalAccentBottom: recommend.opacity(0.55),
            petalAccentLeft: selection.opacity(0.55),
            petalAccentTop: Color.primary.opacity(0.40),
            stroke: Color.primary.opacity(0.4),
            strokeSelected: selection,
            strokeWidth: 1.5,
            strokeWidthSelected: 3.5,
            text: Color.primary,
            textSecondary: Color.secondary,
            selection: selection,
            recommendMark: recommend,
            chipIdleFill: Color.primary.opacity(0.12),
            chipSelectedFill: selection.opacity(0.28),
            keyCapFill: Color(nsColor: .controlBackgroundColor),
            keyCapStroke: Color.primary.opacity(0.3),
            pointerGlow: selection.opacity(0.45),
            previewFill: NSColor.systemPink.withAlphaComponent(previewOpacity * 0.7),
            previewStroke: NSColor.systemPink.withAlphaComponent(0.95),
            previewMainFill: NSColor.systemGreen.withAlphaComponent(previewOpacity),
            previewMainStroke: NSColor.systemGreen.withAlphaComponent(0.95),
            previewLabelBackground: NSColor.labelColor.withAlphaComponent(0.8),
            previewLabelText: NSColor.textBackgroundColor,
            previewOpacity: previewOpacity
        )
    }

    /// Achromatopsie / monochromatisme — luminance only.
    private static func achromatopsia(previewOpacity: Double) -> WheelTheme {
        let selection = Color.white
        let recommend = Color(white: 0.72)
        let idle = Color(white: 0.38)
        return WheelTheme(
            preset: .achromatopsia,
            backplateKind: .solid,
            backplateOpacity: 1.0,
            backplateSolid: Color.black,
            petalIdle: idle,
            petalSelected: selection.opacity(0.92),
            petalAccentRight: Color(white: 0.45),
            petalAccentBottom: Color(white: 0.38),
            petalAccentLeft: Color(white: 0.52),
            petalAccentTop: Color(white: 0.60),
            stroke: Color.white.opacity(0.55),
            strokeSelected: Color.white,
            strokeWidth: 2,
            strokeWidthSelected: 4,
            text: Color.white,
            textSecondary: Color(white: 0.78),
            selection: selection,
            recommendMark: recommend,
            chipIdleFill: Color(white: 0.22),
            chipSelectedFill: Color.white.opacity(0.28),
            keyCapFill: Color(white: 0.92),
            keyCapStroke: Color.black,
            pointerGlow: Color.white.opacity(0.5),
            previewFill: NSColor.white.withAlphaComponent(previewOpacity * 0.55),
            previewStroke: NSColor.white,
            previewMainFill: NSColor(white: 0.75, alpha: previewOpacity),
            previewMainStroke: NSColor.white,
            previewLabelBackground: NSColor.black,
            previewLabelText: .white,
            previewOpacity: previewOpacity
        )
    }

    /// Catppuccin Mocha — values aligned with Terra / catppuccin palette.
    private static func catppuccin(backplateOpacity: Double, previewOpacity: Double) -> WheelTheme {
        let base = rgb(30, 30, 46)       // base
        let text = rgb(205, 214, 244)    // text
        let subtext = rgb(166, 173, 200) // subtext0
        let surface = rgb(49, 50, 68)    // surface0
        let blue = rgb(137, 180, 250)
        let green = rgb(166, 227, 161)
        let peach = rgb(250, 179, 135)
        let mauve = rgb(203, 166, 247)
        let yellow = rgb(249, 226, 175)
        let teal = rgb(148, 226, 213)
        let selection = peach
        return WheelTheme(
            preset: .catppuccin,
            backplateKind: .solid,
            backplateOpacity: backplateOpacity,
            backplateSolid: base,
            petalIdle: Color.white.opacity(0.45),
            petalSelected: selection.opacity(0.82),
            petalAccentRight: blue.opacity(0.55),
            petalAccentBottom: green.opacity(0.55),
            petalAccentLeft: peach.opacity(0.55),
            petalAccentTop: mauve.opacity(0.55),
            stroke: text.opacity(0.28),
            strokeSelected: selection,
            strokeWidth: 1.5,
            strokeWidthSelected: 3,
            text: text,
            textSecondary: subtext,
            selection: selection,
            recommendMark: yellow,
            chipIdleFill: surface,
            chipSelectedFill: selection.opacity(0.32),
            keyCapFill: rgb(69, 71, 90), // surface1
            keyCapStroke: text.opacity(0.22),
            pointerGlow: teal.opacity(0.45),
            previewFill: nsRGB(148, 226, 213, alpha: previewOpacity * 0.75),
            previewStroke: nsRGB(148, 226, 213, alpha: 0.95),
            previewMainFill: nsRGB(250, 179, 135, alpha: previewOpacity),
            previewMainStroke: nsRGB(250, 179, 135, alpha: 0.95),
            previewLabelBackground: nsRGB(24, 24, 37, alpha: 0.9), // mantle
            previewLabelText: nsRGB(205, 214, 244, alpha: 1),
            previewOpacity: previewOpacity
        )
    }

    /// Community Material Theme Ocean — as embedded in Terra.
    private static func material(backplateOpacity: Double, previewOpacity: Double) -> WheelTheme {
        let base = rgb(15, 17, 26)        // #0F111A
        let text = rgb(143, 147, 162)     // #8F93A2 (variables) — bump for HUD
        let label = rgb(255, 255, 255)
        let cyan = rgb(137, 221, 255)     // #89DDFF
        let purple = rgb(199, 146, 234)   // #C792EA
        let orange = rgb(247, 140, 108)   // #F78C6C
        let green = rgb(195, 232, 141)    // #C3E88D
        let blue = rgb(130, 170, 255)     // #82AAFF
        let yellow = rgb(255, 203, 107)   // #FFCB6B
        let surface = rgb(26, 29, 41)
        let selection = cyan
        return WheelTheme(
            preset: .material,
            backplateKind: .solid,
            backplateOpacity: backplateOpacity,
            backplateSolid: base,
            petalIdle: Color.white.opacity(0.45),
            petalSelected: selection.opacity(0.75),
            petalAccentRight: blue.opacity(0.55),
            petalAccentBottom: green.opacity(0.55),
            petalAccentLeft: orange.opacity(0.55),
            petalAccentTop: purple.opacity(0.55),
            stroke: label.opacity(0.22),
            strokeSelected: selection,
            strokeWidth: 1.5,
            strokeWidthSelected: 3,
            text: label,
            textSecondary: text,
            selection: selection,
            recommendMark: yellow,
            chipIdleFill: surface,
            chipSelectedFill: selection.opacity(0.28),
            keyCapFill: rgb(36, 40, 59),
            keyCapStroke: label.opacity(0.2),
            pointerGlow: cyan.opacity(0.45),
            previewFill: nsRGB(137, 221, 255, alpha: previewOpacity * 0.7),
            previewStroke: nsRGB(137, 221, 255, alpha: 0.95),
            previewMainFill: nsRGB(199, 146, 234, alpha: previewOpacity),
            previewMainStroke: nsRGB(199, 146, 234, alpha: 0.95),
            previewLabelBackground: nsRGB(15, 17, 26, alpha: 0.92),
            previewLabelText: .white,
            previewOpacity: previewOpacity
        )
    }

    /// Official Dracula base palette (as in Terra’s embedded VS Code theme).
    private static func dracula(backplateOpacity: Double, previewOpacity: Double) -> WheelTheme {
        let background = rgb(40, 42, 54)  // #282A36
        let foreground = rgb(248, 248, 242)
        let current = rgb(68, 71, 90)     // #44475A
        let comment = rgb(98, 114, 164)  // #6272A4
        let cyan = rgb(139, 233, 253)    // #8BE9FD
        let green = rgb(80, 250, 123)    // #50FA7B
        let orange = rgb(255, 184, 108)  // #FFB86C
        let pink = rgb(255, 121, 198)    // #FF79C6
        let purple = rgb(189, 147, 249)  // #BD93F9
        let yellow = rgb(241, 250, 140)  // #F1FA8C
        let selection = pink
        return WheelTheme(
            preset: .dracula,
            backplateKind: .solid,
            backplateOpacity: backplateOpacity,
            backplateSolid: background,
            petalIdle: Color.white.opacity(0.45),
            petalSelected: selection.opacity(0.8),
            petalAccentRight: cyan.opacity(0.55),
            petalAccentBottom: green.opacity(0.55),
            petalAccentLeft: orange.opacity(0.55),
            petalAccentTop: purple.opacity(0.55),
            stroke: foreground.opacity(0.28),
            strokeSelected: selection,
            strokeWidth: 1.5,
            strokeWidthSelected: 3,
            text: foreground,
            textSecondary: comment,
            selection: selection,
            recommendMark: yellow,
            chipIdleFill: current,
            chipSelectedFill: selection.opacity(0.32),
            keyCapFill: rgb(52, 55, 70), // #343746
            keyCapStroke: foreground.opacity(0.22),
            pointerGlow: purple.opacity(0.45),
            previewFill: nsRGB(139, 233, 253, alpha: previewOpacity * 0.7),
            previewStroke: nsRGB(139, 233, 253, alpha: 0.95),
            previewMainFill: nsRGB(255, 121, 198, alpha: previewOpacity),
            previewMainStroke: nsRGB(189, 147, 249, alpha: 0.95),
            previewLabelBackground: nsRGB(33, 34, 44, alpha: 0.92), // #21222C
            previewLabelText: nsRGB(248, 248, 242, alpha: 1),
            previewOpacity: previewOpacity
        )
    }
}
