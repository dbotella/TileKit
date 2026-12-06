import AppKit
import SwiftUI
import Testing
@testable import TileKit

@Suite("Vision accessibility themes")
struct VisionThemeTests {
    @Test("vision presets are registered")
    func registered() {
        let vision = Set(WheelThemePreset.visionAccessible)
        #expect(vision.contains(.colorblind))
        #expect(vision.contains(.protanopia))
        #expect(vision.contains(.tritanopia))
        #expect(vision.contains(.achromatopsia))
        #expect(WheelThemePreset.allCases.count >= 11)
    }

    @Test("each vision theme keeps selection distinct from recommend mark")
    func selectionDistinctFromRecommend() {
        for preset in WheelThemePreset.visionAccessible {
            let theme = WheelThemeResolver.resolve(
                settings: WheelThemeSettings(preset: preset),
                reduceTransparency: false,
                increaseContrast: false
            )
            #expect(theme.selection != theme.recommendMark, "\(preset)")
            let chrome = AppChromeResolver.resolve(preset: preset)
            #expect(chrome.focus != chrome.ok || preset == .achromatopsia, "\(preset)")
            #expect(chrome.accent != chrome.danger || preset == .achromatopsia, "\(preset)")
        }
    }

    @Test("deuteranopia and protanopia avoid relying on red-vs-green accents")
    func redGreenSafe() {
        let deutan = AppChromeResolver.resolve(preset: .colorblind)
        let protan = AppChromeResolver.resolve(preset: .protanopia)
        // Blue / yellow / orange family — not green-vs-red brand teal
        #expect(deutan.accent != AppChromeResolver.resolve(preset: .system).accent)
        #expect(protan.accent != AppChromeResolver.resolve(preset: .system).ok)
        #expect(deutan.focus != deutan.ok)
        #expect(protan.focus != protan.ok)
    }

    @Test("tritanopia accent is not blue-yellow pair with focus")
    func tritanSafe() {
        let chrome = AppChromeResolver.resolve(preset: .tritanopia)
        let theme = WheelThemeResolver.resolve(
            settings: WheelThemeSettings(preset: .tritanopia),
            reduceTransparency: false,
            increaseContrast: false
        )
        #expect(chrome.accent != chrome.focus)
        #expect(theme.selection != theme.recommendMark)
    }

    @Test("achromatopsia is grayscale with strong luminance gap")
    func achromatopsiaGray() {
        let chrome = AppChromeResolver.resolve(preset: .achromatopsia)
        #expect(chrome.preferredColorScheme == .dark)
        #expect(isNearGray(chrome.accent))
        #expect(isNearGray(chrome.focus))
        #expect(isNearGray(chrome.panelBackground))
        let textL = relativeLuminance(chrome.textPrimary)
        let panelL = relativeLuminance(chrome.panelBackground)
        #expect(textL - panelL >= 0.45)
    }

    @Test("legacy colorblind raw value still decodes as deuteranopia-safe theme")
    func legacyColorblindAlias() {
        #expect(WheelThemePreset(rawValue: "colorblind") == .colorblind)
        let theme = WheelThemeResolver.resolve(
            settings: WheelThemeSettings(preset: .colorblind),
            reduceTransparency: false,
            increaseContrast: false
        )
        #expect(theme.preset == .colorblind)
    }
}

private func isNearGray(_ color: Color) -> Bool {
    guard let c = NSColor(color).usingColorSpace(.sRGB) else { return false }
    let maxDelta = max(
        abs(c.redComponent - c.greenComponent),
        abs(c.greenComponent - c.blueComponent),
        abs(c.redComponent - c.blueComponent)
    )
    return maxDelta < 0.08
}

private func relativeLuminance(_ color: Color) -> Double {
    guard let c = NSColor(color).usingColorSpace(.sRGB) else { return 0 }
    func lin(_ v: CGFloat) -> Double {
        let x = Double(v)
        return x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * lin(c.redComponent) + 0.7152 * lin(c.greenComponent) + 0.0722 * lin(c.blueComponent)
}
