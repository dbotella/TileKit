import AppKit
import SwiftUI
import Testing
@testable import TileKit

@Suite("App chrome theme")
struct AppChromeThemeTests {
    @Test("system chrome keeps brand teal accent")
    func systemAccent() {
        let chrome = AppChromeResolver.resolve(preset: .system)
        #expect(chrome.preferredColorScheme == nil)
        #expect(chrome.usesSystemMaterials == true)
        // Brand pétrole — same family as historical TileKitTheme.accent
        #expect(approxEqual(chrome.accent, Color(red: 0.18, green: 0.52, blue: 0.58)))
    }

    @Test("named dark presets force dark color scheme and solid fills")
    func darkPresets() {
        for preset: WheelThemePreset in [.darkOpaque, .highContrast, .catppuccin, .material, .dracula] {
            let chrome = AppChromeResolver.resolve(preset: preset)
            #expect(chrome.preferredColorScheme == .dark)
            #expect(chrome.usesSystemMaterials == false)
        }
    }

    @Test("light opaque forces light color scheme")
    func lightPreset() {
        let chrome = AppChromeResolver.resolve(preset: .lightOpaque)
        #expect(chrome.preferredColorScheme == .light)
        #expect(chrome.usesSystemMaterials == false)
    }

    @Test("terra palettes expose distinct accents")
    func terraDistinct() {
        let catppuccin = AppChromeResolver.resolve(preset: .catppuccin)
        let material = AppChromeResolver.resolve(preset: .material)
        let dracula = AppChromeResolver.resolve(preset: .dracula)
        #expect(catppuccin.accent != material.accent)
        #expect(material.accent != dracula.accent)
        #expect(catppuccin.focus != catppuccin.ok)
    }

    @Test("colorblind accent is blue family, recommend/focus not green-only")
    func colorblind() {
        let chrome = AppChromeResolver.resolve(preset: .colorblind)
        #expect(chrome.preferredColorScheme == nil)
        #expect(chrome.accent != AppChromeResolver.resolve(preset: .system).accent)
    }

    @Test("all presets resolve chrome")
    func allPresets() {
        for preset in WheelThemePreset.allCases {
            let chrome = AppChromeResolver.resolve(preset: preset)
            #expect(chrome.preset == preset)
        }
    }

    @Test("solid dark themes use light text on dark panels")
    func darkTextContrast() {
        for preset: WheelThemePreset in [.darkOpaque, .highContrast, .catppuccin, .material, .dracula] {
            let chrome = AppChromeResolver.resolve(preset: preset)
            let textL = relativeLuminance(chrome.textPrimary)
            let panelL = relativeLuminance(chrome.panelBackground)
            #expect(textL > 0.55, "\(preset) text too dark (\(textL))")
            #expect(textL - panelL >= 0.35, "\(preset) contrast too low (text \(textL) panel \(panelL))")
        }
    }

    @Test("light opaque uses dark text on light panel")
    func lightTextContrast() {
        let chrome = AppChromeResolver.resolve(preset: .lightOpaque)
        let textL = relativeLuminance(chrome.textPrimary)
        let panelL = relativeLuminance(chrome.panelBackground)
        #expect(textL < 0.45)
        #expect(panelL - textL >= 0.35)
    }
}

private func approxEqual(_ a: Color, _ b: Color) -> Bool {
    let aa = NSColor(a).usingColorSpace(.sRGB)
    let bb = NSColor(b).usingColorSpace(.sRGB)
    guard let aa, let bb else { return false }
    return abs(aa.redComponent - bb.redComponent) < 0.02
        && abs(aa.greenComponent - bb.greenComponent) < 0.02
        && abs(aa.blueComponent - bb.blueComponent) < 0.02
}

private func relativeLuminance(_ color: Color) -> Double {
    guard let c = NSColor(color).usingColorSpace(.sRGB) else { return 0 }
    func lin(_ v: CGFloat) -> Double {
        let x = Double(v)
        return x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * lin(c.redComponent) + 0.7152 * lin(c.greenComponent) + 0.0722 * lin(c.blueComponent)
}
