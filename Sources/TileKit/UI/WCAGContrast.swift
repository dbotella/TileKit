import AppKit
import Foundation
import SwiftUI

/// WCAG 2.x contrast helpers for TileKit theme regression tests.
public enum WCAGContrast {
    public struct RGBA: Equatable, Sendable {
        public var red: Double
        public var green: Double
        public var blue: Double
        public var alpha: Double

        public init(red: Double, green: Double, blue: Double, alpha: Double) {
            self.red = red
            self.green = green
            self.blue = blue
            self.alpha = alpha
        }

        public static let white = RGBA(red: 1, green: 1, blue: 1, alpha: 1)
        public static let black = RGBA(red: 0, green: 0, blue: 0, alpha: 1)
    }

    /// Relative luminance (sRGB, WCAG 2).
    public static func relativeLuminance(red: Double, green: Double, blue: Double) -> Double {
        func linearize(_ channel: Double) -> Double {
            let c = min(1, max(0, channel))
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        let r = linearize(red)
        let g = linearize(green)
        let b = linearize(blue)
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
    }

    public static func relativeLuminance(_ color: RGBA) -> Double {
        relativeLuminance(red: color.red, green: color.green, blue: color.blue)
    }

    /// Source-over composite in sRGB (good enough for contrast gates).
    public static func composite(_ foreground: RGBA, over background: RGBA) -> RGBA {
        let a = min(1, max(0, foreground.alpha))
        let inv = 1 - a
        return RGBA(
            red: foreground.red * a + background.red * inv,
            green: foreground.green * a + background.green * inv,
            blue: foreground.blue * a + background.blue * inv,
            alpha: 1
        )
    }

    /// Contrast ratio of `foreground` drawn over opaque `background` (WCAG).
    public static func contrastRatio(foreground: RGBA, background: RGBA) -> Double {
        let opaqueBackground = RGBA(
            red: background.red,
            green: background.green,
            blue: background.blue,
            alpha: 1
        )
        let painted = composite(foreground, over: opaqueBackground)
        let l1 = relativeLuminance(painted)
        let l2 = relativeLuminance(opaqueBackground)
        let lighter = max(l1, l2)
        let darker = min(l1, l2)
        return (lighter + 0.05) / (darker + 0.05)
    }

    public static func resolve(_ color: NSColor) -> RGBA? {
        guard let rgb = color.usingColorSpace(.sRGB) ?? color.usingColorSpace(.deviceRGB) else {
            return nil
        }
        return RGBA(
            red: Double(rgb.redComponent),
            green: Double(rgb.greenComponent),
            blue: Double(rgb.blueComponent),
            alpha: Double(rgb.alphaComponent)
        )
    }

    public static func resolve(_ color: Color, appearance: NSAppearance) -> RGBA? {
        var result: RGBA?
        appearance.performAsCurrentDrawingAppearance {
            result = resolve(NSColor(color))
        }
        return result
    }
}

/// Contrast audit for a resolved wheel theme (text ≥ 4.5:1, idle petal ≥ 3:1).
public enum WheelThemeContrastAudit {
    public static let textMinimum = 4.5
    public static let petalIdleMinimum = 3.0

    public struct Report: Equatable, Sendable {
        public var preset: WheelThemePreset
        public var minTextRatio: Double
        public var minPetalIdleRatio: Double
        public var samples: [Sample]

        public struct Sample: Equatable, Sendable {
            public var appearanceName: String
            public var underlying: String
            public var textRatio: Double
            public var petalIdleRatio: Double
        }

        public var textPasses: Bool { minTextRatio + 1e-9 >= textMinimum }
        public var petalIdlePasses: Bool { minPetalIdleRatio + 1e-9 >= petalIdleMinimum }
        public var passes: Bool { textPasses && petalIdlePasses }
    }

    /// Worst-case underlays for translucent / material backplates.
    public static let worstCaseUnderlays: [WCAGContrast.RGBA] = [.white, .black]

    public static func report(
        for theme: WheelTheme,
        appearances: [NSAppearance] = [
            NSAppearance(named: .aqua)!,
            NSAppearance(named: .darkAqua)!,
        ]
    ) -> Report {
        var samples: [Report.Sample] = []
        var minText = Double.greatestFiniteMagnitude
        var minPetal = Double.greatestFiniteMagnitude

        for appearance in appearances {
            guard let text = WCAGContrast.resolve(theme.text, appearance: appearance),
                  let petalIdle = WCAGContrast.resolve(theme.petalIdle, appearance: appearance),
                  let backplate = WCAGContrast.resolve(theme.backplateSolid, appearance: appearance)
            else {
                continue
            }

            // Adaptive tokens (Color.primary / windowBackground) only make sense against a
            // matching desk. Fixed palettes still try white and black underlays.
            let underlays: [(String, WCAGContrast.RGBA)]
            let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            if theme.backplateKind == .regularMaterial || Self.usesAdaptiveColors(theme.preset) {
                underlays = dark ? [("black", .black)] : [("white", .white)]
            } else {
                underlays = [("white", .white), ("black", .black)]
            }

            for (name, underlay) in underlays {
                let plate = WCAGContrast.RGBA(
                    red: backplate.red,
                    green: backplate.green,
                    blue: backplate.blue,
                    alpha: backplate.alpha * theme.backplateOpacity
                )
                let background: WCAGContrast.RGBA
                if theme.backplateKind == .regularMaterial {
                    // Material: underlay shows through — use the paired solid as worst case.
                    background = underlay
                } else {
                    background = WCAGContrast.composite(plate, over: underlay)
                }

                let textRatio = WCAGContrast.contrastRatio(foreground: text, background: background)
                let petalRatio = WCAGContrast.contrastRatio(foreground: petalIdle, background: background)
                minText = min(minText, textRatio)
                minPetal = min(minPetal, petalRatio)
                samples.append(
                    Report.Sample(
                        appearanceName: appearance.name.rawValue,
                        underlying: name,
                        textRatio: textRatio,
                        petalIdleRatio: petalRatio
                    )
                )
            }
        }

        if samples.isEmpty {
            minText = 0
            minPetal = 0
        }

        return Report(
            preset: theme.preset,
            minTextRatio: minText,
            minPetalIdleRatio: minPetal,
            samples: samples
        )
    }

    private static func usesAdaptiveColors(_ preset: WheelThemePreset) -> Bool {
        switch preset {
        case .system, .colorblind, .protanopia, .tritanopia:
            return true
        case .darkOpaque, .lightOpaque, .highContrast, .achromatopsia,
             .catppuccin, .material, .dracula:
            return false
        }
    }
}
