import AppKit
import Foundation
import SwiftUI

/// App-wide chrome tokens derived from the same presets as the layout wheel.
/// Menu bar, Settings, selector and cards read these — not a separate palette.
public struct AppChromePalette: Equatable, Sendable {
    public var preset: WheelThemePreset
    public var preferredColorScheme: ColorScheme?
    /// When true, panel/card fills track macOS materials / control colors.
    public var usesSystemMaterials: Bool
    public var accent: Color
    public var focus: Color
    public var ok: Color
    public var danger: Color
    public var warn: Color
    public var panelBackground: Color
    public var cardFill: Color
    public var border: Color
    public var mutedFill: Color
    public var suggest: Color
    public var textPrimary: Color
    public var textSecondary: Color

    public static let systemDefault = AppChromeResolver.resolve(preset: .system)
}

public enum AppChromeResolver {
    public static func resolve(preset: WheelThemePreset) -> AppChromePalette {
        switch preset {
        case .system:
            return system()
        case .darkOpaque:
            return darkOpaque()
        case .lightOpaque:
            return lightOpaque()
        case .highContrast:
            return highContrast()
        case .colorblind:
            return deuteranopia()
        case .protanopia:
            return protanopia()
        case .tritanopia:
            return tritanopia()
        case .achromatopsia:
            return achromatopsia()
        case .catppuccin:
            return catppuccin()
        case .material:
            return material()
        case .dracula:
            return dracula()
        }
    }

    private static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color {
        Color(red: r / 255, green: g / 255, blue: b / 255)
    }

    private static func system() -> AppChromePalette {
        AppChromePalette(
            preset: .system,
            preferredColorScheme: nil,
            usesSystemMaterials: true,
            accent: Color(red: 0.18, green: 0.52, blue: 0.58),
            focus: Color.orange,
            ok: Color(red: 0.22, green: 0.62, blue: 0.38),
            danger: Color(red: 0.82, green: 0.28, blue: 0.28),
            warn: Color.orange,
            panelBackground: Color(nsColor: .windowBackgroundColor),
            cardFill: Color(nsColor: .controlBackgroundColor),
            border: Color.primary.opacity(0.12),
            mutedFill: Color.primary.opacity(0.06),
            suggest: Color.orange,
            textPrimary: Color.primary,
            textSecondary: Color.secondary
        )
    }

    private static func darkOpaque() -> AppChromePalette {
        let accent = Color(red: 0.25, green: 0.72, blue: 0.78)
        let focus = Color(red: 1.0, green: 0.62, blue: 0.22)
        return AppChromePalette(
            preset: .darkOpaque,
            preferredColorScheme: .dark,
            usesSystemMaterials: false,
            accent: accent,
            focus: focus,
            ok: Color(red: 0.45, green: 0.80, blue: 0.55),
            danger: Color(red: 0.95, green: 0.40, blue: 0.40),
            warn: focus,
            panelBackground: Color(red: 0.07, green: 0.07, blue: 0.08),
            cardFill: Color.white.opacity(0.14),
            border: Color.white.opacity(0.28),
            mutedFill: Color.white.opacity(0.16),
            suggest: focus,
            textPrimary: Color.white,
            textSecondary: Color.white.opacity(0.78)
        )
    }

    private static func lightOpaque() -> AppChromePalette {
        let focus = Color(red: 0.85, green: 0.35, blue: 0.05)
        return AppChromePalette(
            preset: .lightOpaque,
            preferredColorScheme: .light,
            usesSystemMaterials: false,
            accent: Color(red: 0.12, green: 0.48, blue: 0.55),
            focus: focus,
            ok: Color(red: 0.20, green: 0.55, blue: 0.35),
            danger: Color(red: 0.80, green: 0.22, blue: 0.22),
            warn: focus,
            panelBackground: Color(red: 0.96, green: 0.96, blue: 0.97),
            cardFill: Color.white,
            border: Color.black.opacity(0.12),
            mutedFill: Color.black.opacity(0.05),
            suggest: focus,
            textPrimary: Color.black.opacity(0.92),
            textSecondary: Color.black.opacity(0.55)
        )
    }

    private static func highContrast() -> AppChromePalette {
        AppChromePalette(
            preset: .highContrast,
            preferredColorScheme: .dark,
            usesSystemMaterials: false,
            accent: Color.yellow,
            focus: Color.yellow,
            ok: Color.green,
            danger: Color.red,
            warn: Color.yellow,
            panelBackground: Color.black,
            cardFill: Color.white.opacity(0.12),
            border: Color.white,
            mutedFill: Color.white.opacity(0.16),
            suggest: Color.yellow,
            textPrimary: Color.white,
            textSecondary: Color.white.opacity(0.85)
        )
    }

    /// Deutéranopie — bleu + jaune/orange (jamais rouge vs vert).
    private static func deuteranopia() -> AppChromePalette {
        let accent = Color(red: 0.12, green: 0.42, blue: 0.92)
        let focus = Color(red: 0.98, green: 0.78, blue: 0.12)
        let warn = Color(red: 0.95, green: 0.55, blue: 0.12)
        return AppChromePalette(
            preset: .colorblind,
            preferredColorScheme: nil,
            usesSystemMaterials: true,
            accent: accent,
            focus: focus,
            ok: accent,
            danger: warn,
            warn: warn,
            panelBackground: Color(nsColor: .windowBackgroundColor),
            cardFill: Color(nsColor: .controlBackgroundColor),
            border: Color.primary.opacity(0.18),
            mutedFill: Color.primary.opacity(0.08),
            suggest: focus,
            textPrimary: Color.primary,
            textSecondary: Color.secondary
        )
    }

    /// Protanopie — cyan + jaune ; danger = orange clair (pas rouge sombre).
    private static func protanopia() -> AppChromePalette {
        let accent = Color(red: 0.05, green: 0.72, blue: 0.88)
        let focus = Color(red: 1.0, green: 0.86, blue: 0.20)
        let warn = Color(red: 0.95, green: 0.62, blue: 0.18)
        return AppChromePalette(
            preset: .protanopia,
            preferredColorScheme: nil,
            usesSystemMaterials: true,
            accent: accent,
            focus: focus,
            ok: accent,
            danger: warn,
            warn: warn,
            panelBackground: Color(nsColor: .windowBackgroundColor),
            cardFill: Color(nsColor: .controlBackgroundColor),
            border: Color.primary.opacity(0.18),
            mutedFill: Color.primary.opacity(0.08),
            suggest: focus,
            textPrimary: Color.primary,
            textSecondary: Color.secondary
        )
    }

    /// Tritanopie — magenta + vert (éviter bleu/jaune).
    private static func tritanopia() -> AppChromePalette {
        let accent = Color(red: 0.92, green: 0.20, blue: 0.55)
        let focus = Color(red: 0.15, green: 0.72, blue: 0.35)
        let ok = Color(red: 0.05, green: 0.58, blue: 0.28)
        let warn = Color(red: 0.95, green: 0.40, blue: 0.30)
        return AppChromePalette(
            preset: .tritanopia,
            preferredColorScheme: nil,
            usesSystemMaterials: true,
            accent: accent,
            focus: focus,
            ok: ok,
            danger: warn,
            warn: warn,
            panelBackground: Color(nsColor: .windowBackgroundColor),
            cardFill: Color(nsColor: .controlBackgroundColor),
            border: Color.primary.opacity(0.18),
            mutedFill: Color.primary.opacity(0.08),
            suggest: focus,
            textPrimary: Color.primary,
            textSecondary: Color.secondary
        )
    }

    /// Achromatopsie — gris + luminance ; sémantique portée par symboles + contraste.
    private static func achromatopsia() -> AppChromePalette {
        AppChromePalette(
            preset: .achromatopsia,
            preferredColorScheme: .dark,
            usesSystemMaterials: false,
            accent: Color(white: 0.92),
            focus: Color(white: 0.78),
            ok: Color(white: 0.85),
            danger: Color(white: 0.55),
            warn: Color(white: 0.70),
            panelBackground: Color.black,
            cardFill: Color(white: 0.16),
            border: Color.white.opacity(0.45),
            mutedFill: Color(white: 0.22),
            suggest: Color(white: 0.78),
            textPrimary: Color.white,
            textSecondary: Color(white: 0.78)
        )
    }

    private static func catppuccin() -> AppChromePalette {
        let peach = rgb(250, 179, 135)
        let teal = rgb(148, 226, 213)
        let green = rgb(166, 227, 161)
        let red = rgb(243, 139, 168)
        let yellow = rgb(249, 226, 175)
        let text = rgb(205, 214, 244)
        let subtext = rgb(166, 173, 200)
        return AppChromePalette(
            preset: .catppuccin,
            preferredColorScheme: .dark,
            usesSystemMaterials: false,
            accent: teal,
            focus: peach,
            ok: green,
            danger: red,
            warn: yellow,
            panelBackground: rgb(30, 30, 46),
            cardFill: rgb(49, 50, 68),
            border: text.opacity(0.16),
            mutedFill: rgb(69, 71, 90).opacity(0.7),
            suggest: peach,
            textPrimary: text,
            textSecondary: subtext
        )
    }

    private static func material() -> AppChromePalette {
        let cyan = rgb(137, 221, 255)
        let purple = rgb(199, 146, 234)
        let green = rgb(195, 232, 141)
        let red = rgb(247, 140, 108)
        let yellow = rgb(255, 203, 107)
        return AppChromePalette(
            preset: .material,
            preferredColorScheme: .dark,
            usesSystemMaterials: false,
            accent: cyan,
            focus: purple,
            ok: green,
            danger: red,
            warn: yellow,
            panelBackground: rgb(15, 17, 26),
            cardFill: rgb(26, 29, 41),
            border: Color.white.opacity(0.14),
            mutedFill: rgb(36, 40, 59),
            suggest: purple,
            textPrimary: Color.white,
            textSecondary: rgb(143, 147, 162)
        )
    }

    private static func dracula() -> AppChromePalette {
        let pink = rgb(255, 121, 198)
        let purple = rgb(189, 147, 249)
        let green = rgb(80, 250, 123)
        let red = rgb(255, 85, 85)
        let yellow = rgb(241, 250, 140)
        let cyan = rgb(139, 233, 253)
        let foreground = rgb(248, 248, 242)
        let comment = rgb(98, 114, 164)
        return AppChromePalette(
            preset: .dracula,
            preferredColorScheme: .dark,
            usesSystemMaterials: false,
            accent: cyan,
            focus: pink,
            ok: green,
            danger: red,
            warn: yellow,
            panelBackground: rgb(40, 42, 54),
            cardFill: rgb(68, 71, 90),
            border: foreground.opacity(0.16),
            mutedFill: rgb(52, 55, 70),
            suggest: purple,
            textPrimary: foreground,
            textSecondary: comment
        )
    }
}

/// Live chrome used by `TileKitTheme` static color accessors.
@MainActor
public enum AppChromeStore {
    public static var current: AppChromePalette = .systemDefault

    public static func apply(preset: WheelThemePreset) {
        current = AppChromeResolver.resolve(preset: preset)
    }

    public static func apply(settings: WheelThemeSettings) {
        apply(preset: settings.preset)
    }
}
