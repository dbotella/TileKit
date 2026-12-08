import Foundation
import Testing
@testable import TileKit

@Suite("Master enable settings")
struct MasterEnableSettingsTests {
    private func isolatedDefaults() -> UserDefaults {
        let suite = "tilekit.tests.master.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    @Test("enabled by default")
    func defaultOn() {
        let defaults = isolatedDefaults()
        #expect(MasterEnableSettings.isEnabled(defaults: defaults))
    }

    @Test("persists disable and re-enable")
    func roundTrip() {
        let defaults = isolatedDefaults()
        MasterEnableSettings.setEnabled(false, defaults: defaults)
        #expect(MasterEnableSettings.isEnabled(defaults: defaults) == false)
        MasterEnableSettings.setEnabled(true, defaults: defaults)
        #expect(MasterEnableSettings.isEnabled(defaults: defaults))
    }
}

@Suite("Menu bar glyph presence")
struct MenuBarGlyphPresenceTests {
    @Test("paused glyph is a distinct template from unmanaged")
    func pausedDistinct() {
        let paused = MenuBarGlyphRenderer.image(state: .paused, windowCount: 0)
        let unmanaged = MenuBarGlyphRenderer.image(state: .unmanaged, windowCount: 0)
        #expect(paused.isTemplate)
        #expect(unmanaged.isTemplate)
        #expect(paused.tiffRepresentation != unmanaged.tiffRepresentation)
    }

    @Test("attention badge produces a non-template composite")
    func attentionBadge() {
        let base = MenuBarGlyphRenderer.image(state: .unmanaged, windowCount: 0)
        let badged = MenuBarGlyphRenderer.image(
            state: .unmanaged,
            windowCount: 0,
            attentionCount: 3
        )
        #expect(base.isTemplate)
        #expect(badged.isTemplate == false)
        #expect(badged.tiffRepresentation != base.tiffRepresentation)
    }

    @Test("zero attention keeps template glyph")
    func zeroAttentionStaysTemplate() {
        let image = MenuBarGlyphRenderer.image(
            state: .layout(.columns),
            windowCount: 2,
            attentionCount: 0
        )
        #expect(image.isTemplate)
    }

    @Test("hide menu bar icon preference round-trips")
    func hideIconPreference() {
        let suite = "tilekit.tests.hideicon.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        #expect(MenuBarVisibilitySettings.isVisible(defaults: defaults))
        MenuBarVisibilitySettings.setVisible(false, defaults: defaults)
        #expect(MenuBarVisibilitySettings.isVisible(defaults: defaults) == false)
        MenuBarVisibilitySettings.setVisible(true, defaults: defaults)
        #expect(MenuBarVisibilitySettings.isVisible(defaults: defaults))
    }
}
