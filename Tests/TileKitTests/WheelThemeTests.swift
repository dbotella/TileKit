import Testing
@testable import TileKit

@Suite("Wheel theme")
struct WheelThemeTests {
    @Test("clamps backplate opacity to 60…100%")
    func clampBackplate() {
        #expect(WheelThemeSettings.clampBackplate(0.2) == 0.6)
        #expect(WheelThemeSettings.clampBackplate(1.5) == 1.0)
        #expect(WheelThemeSettings.clampBackplate(0.85) == 0.85)
    }

    @Test("reduce transparency forces solid opaque backplate")
    func reduceTransparency() {
        let theme = WheelThemeResolver.resolve(
            settings: WheelThemeSettings(preset: .system, backplateOpacity: 0.7, previewOpacity: 0.2),
            reduceTransparency: true,
            increaseContrast: false
        )
        #expect(theme.backplateKind == .solid)
        #expect(theme.backplateOpacity == 1.0)
        #expect(theme.previewOpacity >= 0.32)
    }

    @Test("increase contrast selects high-contrast preset")
    func increaseContrast() {
        let theme = WheelThemeResolver.resolve(
            settings: WheelThemeSettings(preset: .system, backplateOpacity: 0.7, previewOpacity: 0.2),
            reduceTransparency: false,
            increaseContrast: true
        )
        #expect(theme.preset == .highContrast)
        #expect(theme.backplateKind == .solid)
        #expect(theme.strokeWidthSelected >= 3)
    }

    @Test("colorblind selection is not the same as system orange accent family")
    func colorblindDistinct() {
        let colorblind = WheelThemeResolver.resolve(
            settings: WheelThemeSettings(preset: .colorblind),
            reduceTransparency: false,
            increaseContrast: false
        )
        let dark = WheelThemeResolver.resolve(
            settings: WheelThemeSettings(preset: .darkOpaque),
            reduceTransparency: false,
            increaseContrast: false
        )
        #expect(colorblind.selection != dark.selection)
        #expect(colorblind.recommendMark != colorblind.selection)
    }

    @Test("all presets resolve without crash")
    func allPresets() {
        for preset in WheelThemePreset.allCases {
            let theme = WheelThemeResolver.resolve(
                settings: WheelThemeSettings(preset: preset),
                reduceTransparency: false,
                increaseContrast: false
            )
            #expect(theme.preset == preset)
            #expect(theme.backplateOpacity >= 0.6)
        }
    }

    @Test("terra-inspired presets are solid and distinct")
    func terraPalettes() {
        let catppuccin = WheelThemeResolver.resolve(
            settings: WheelThemeSettings(preset: .catppuccin),
            reduceTransparency: false,
            increaseContrast: false
        )
        let material = WheelThemeResolver.resolve(
            settings: WheelThemeSettings(preset: .material),
            reduceTransparency: false,
            increaseContrast: false
        )
        let dracula = WheelThemeResolver.resolve(
            settings: WheelThemeSettings(preset: .dracula),
            reduceTransparency: false,
            increaseContrast: false
        )
        #expect(catppuccin.backplateKind == .solid)
        #expect(material.backplateKind == .solid)
        #expect(dracula.backplateKind == .solid)
        #expect(catppuccin.selection != material.selection)
        #expect(material.selection != dracula.selection)
        #expect(catppuccin.recommendMark != catppuccin.selection)
        #expect(WheelThemePreset.allCases.count >= 11)
    }
}
