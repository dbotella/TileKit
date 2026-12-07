import AppKit
import Testing
@testable import TileKit

@Suite("Wheel theme WCAG contrast")
struct WheelThemeContrastTests {
    @Test("WCAG relative luminance and ratio match known values")
    func formulaSanity() {
        let white = WCAGContrast.RGBA.white
        let black = WCAGContrast.RGBA.black
        #expect(abs(WCAGContrast.relativeLuminance(white) - 1.0) < 1e-9)
        #expect(abs(WCAGContrast.relativeLuminance(black) - 0.0) < 1e-9)
        #expect(abs(WCAGContrast.contrastRatio(foreground: black, background: white) - 21.0) < 1e-9)

        let gray = WCAGContrast.RGBA(red: 0.5, green: 0.5, blue: 0.5, alpha: 1)
        let mid = WCAGContrast.contrastRatio(foreground: gray, background: white)
        #expect(mid > 3.5 && mid < 4.0)
    }

    @Test("composite applies source-over alpha")
    func composite() {
        let fg = WCAGContrast.RGBA(red: 1, green: 1, blue: 1, alpha: 0.5)
        let painted = WCAGContrast.composite(fg, over: .black)
        #expect(abs(painted.red - 0.5) < 1e-9)
        #expect(painted.alpha == 1)
    }

    @Test(
        "every wheel preset keeps text ≥ 4.5:1 and idle petal ≥ 3:1 (worst underlay)",
        arguments: WheelThemePreset.allCases
    )
    func presetMeetsWCAG(_ preset: WheelThemePreset) {
        let theme = WheelThemeResolver.resolve(
            settings: WheelThemeSettings(preset: preset, backplateOpacity: 0.85, previewOpacity: 0.28),
            reduceTransparency: false,
            increaseContrast: false
        )
        let report = WheelThemeContrastAudit.report(for: theme)
        #expect(
            report.textPasses,
            "\(preset.rawValue) text min \(String(format: "%.2f", report.minTextRatio)):1 (need \(WheelThemeContrastAudit.textMinimum))"
        )
        #expect(
            report.petalIdlePasses,
            "\(preset.rawValue) petalIdle min \(String(format: "%.2f", report.minPetalIdleRatio)):1 (need \(WheelThemeContrastAudit.petalIdleMinimum))"
        )
    }
}
