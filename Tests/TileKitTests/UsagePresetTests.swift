import Foundation
import Testing
@testable import TileKit

@Suite("Usage presets")
struct UsagePresetTests {
    private let suiteName = "TileKit.UsagePresetTests.\(UUID().uuidString)"

    private func freshDefaults() -> UserDefaults {
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }

    @Test("each preset maps to a distinct snapshot")
    func snapshotsDistinct() {
        let placement = UsagePreset.placement.snapshot
        let paving = UsagePreset.paving.snapshot
        let both = UsagePreset.both.snapshot

        #expect(placement.daemonWanted == false)
        #expect(placement.placementShortcutsEnabled == true)
        #expect(placement.wheelHoldEnabled == false)
        #expect(placement.placementWheelHoldEnabled == true)
        #expect(placement.placeMenuStyle == .expandedTop)
        #expect(placement.showChangeSuggestions == false)
        #expect(placement.showVerdictHeader == false)
        #expect(placement.menuBarIconReflectsLayout == false)

        #expect(paving.daemonWanted == true)
        #expect(paving.placementShortcutsEnabled == false)
        #expect(paving.wheelHoldEnabled == true)
        #expect(paving.placementWheelHoldEnabled == false)
        #expect(paving.placeMenuStyle == .hidden)
        #expect(paving.showChangeSuggestions == true)
        #expect(paving.menuBarIconReflectsLayout == true)

        #expect(both.daemonWanted == true)
        #expect(both.placementShortcutsEnabled == true)
        #expect(both.wheelHoldEnabled == true)
        #expect(both.placementWheelHoldEnabled == true)
        #expect(both.placeMenuStyle == .submenu)
        #expect(both.showPaveMenu == true)
    }

    @Test("derive round-trips placement paving and both")
    func deriveRoundTrip() {
        for preset in [UsagePreset.placement, .paving, .both] {
            let observed = UsageObservedState(snapshot: preset.snapshot)
            #expect(UsagePreset.derive(from: observed) == preset)
        }
    }

    @Test("mismatch yields custom")
    func deriveCustom() {
        var observed = UsageObservedState(snapshot: UsagePreset.both.snapshot)
        observed.wheelHoldEnabled = false
        #expect(UsagePreset.derive(from: observed) == .custom)

        observed = UsageObservedState(snapshot: UsagePreset.placement.snapshot)
        observed.daemonWanted = true
        #expect(UsagePreset.derive(from: observed) == .custom)
    }

    @Test("apply writes observed flags into defaults")
    func applyWritesDefaults() {
        let defaults = freshDefaults()
        UsagePresetStore.apply(.placement, defaults: defaults)
        #expect(WheelHoldSettings.isEnabled(defaults: defaults) == false)
        #expect(PlacementWheelHoldSettings.isEnabled(defaults: defaults))
        #expect(PlacementBindingStore.isEnabled(.leftHalf, defaults: defaults))
        #expect(PlacementBindingStore.isEnabled(.maximize, defaults: defaults))
        #expect(PlacementBindingStore.showInMenu(defaults: defaults))
        #expect(UsagePresetStore.daemonWanted(defaults: defaults) == false)
        #expect(UsagePresetStore.placeMenuStyle(defaults: defaults) == .expandedTop)
        #expect(UsagePreset.derive(from: UsagePresetStore.observe(defaults: defaults)) == .placement)

        UsagePresetStore.apply(.paving, defaults: defaults)
        #expect(WheelHoldSettings.isEnabled(defaults: defaults))
        #expect(PlacementWheelHoldSettings.isEnabled(defaults: defaults) == false)
        #expect(PlacementBindingStore.anyPositioningEnabled(defaults: defaults) == false)
        #expect(UsagePresetStore.placeMenuStyle(defaults: defaults) == .hidden)
        #expect(UsagePresetStore.daemonWanted(defaults: defaults))
        #expect(UsagePreset.derive(from: UsagePresetStore.observe(defaults: defaults)) == .paving)

        UsagePresetStore.apply(.both, defaults: defaults)
        #expect(UsagePreset.derive(from: UsagePresetStore.observe(defaults: defaults)) == .both)
    }

    @Test("existing installs skip onboarding without changing settings")
    func migrationSkipsOnboarding() {
        let defaults = freshDefaults()
        defaults.set(true, forKey: "tilekitDidShowDiscovery_0_10")
        #expect(UsagePresetStore.needsOnboarding(defaults: defaults) == false)
        #expect(UsagePresetStore.onboardingCompleted(defaults: defaults))
        // No preset forced — shortcuts stay off.
        #expect(PlacementBindingStore.anyPositioningEnabled(defaults: defaults) == false)
    }

    @Test("fresh install needs onboarding")
    func freshNeedsOnboarding() {
        let defaults = freshDefaults()
        #expect(UsagePresetStore.needsOnboarding(defaults: defaults))
    }

    @Test("completing onboarding applies chosen preset")
    func completeOnboarding() {
        let defaults = freshDefaults()
        UsagePresetStore.completeOnboarding(with: .placement, defaults: defaults)
        #expect(UsagePresetStore.needsOnboarding(defaults: defaults) == false)
        #expect(UsagePreset.derive(from: UsagePresetStore.observe(defaults: defaults)) == .placement)
    }
}
