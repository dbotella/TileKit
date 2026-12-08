import Foundation
import Testing
@testable import TileKit

@Suite("Ignored apps store")
struct IgnoredAppsStoreTests {
    private func isolatedDefaults() -> UserDefaults {
        let suite = "tilekit.tests.ignored.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    @Test("starts empty and ignores nothing")
    func emptyByDefault() {
        let defaults = isolatedDefaults()
        #expect(IgnoredAppsStore.ignoredOwnerNames(defaults: defaults).isEmpty)
        #expect(IgnoredAppsStore.isIgnored("Safari", defaults: defaults) == false)
    }

    @Test("toggle adds then removes an owner")
    func toggleRoundTrip() {
        let defaults = isolatedDefaults()
        #expect(IgnoredAppsStore.toggle("Safari", defaults: defaults) == true)
        #expect(IgnoredAppsStore.isIgnored("Safari", defaults: defaults))
        #expect(IgnoredAppsStore.ignoredOwnerNames(defaults: defaults) == ["Safari"])
        #expect(IgnoredAppsStore.toggle("Safari", defaults: defaults) == false)
        #expect(IgnoredAppsStore.isIgnored("Safari", defaults: defaults) == false)
    }

    @Test("setIgnored is idempotent and case-sensitive on owner name")
    func setIgnored() {
        let defaults = isolatedDefaults()
        IgnoredAppsStore.setIgnored("Terminal", ignored: true, defaults: defaults)
        IgnoredAppsStore.setIgnored("Terminal", ignored: true, defaults: defaults)
        #expect(IgnoredAppsStore.ignoredOwnerNames(defaults: defaults) == ["Terminal"])
        #expect(IgnoredAppsStore.isIgnored("terminal", defaults: defaults) == false)
        IgnoredAppsStore.setIgnored("Terminal", ignored: false, defaults: defaults)
        #expect(IgnoredAppsStore.ignoredOwnerNames(defaults: defaults).isEmpty)
    }

    @Test("ignores blank owner names")
    func blankIgnored() {
        let defaults = isolatedDefaults()
        IgnoredAppsStore.setIgnored("  ", ignored: true, defaults: defaults)
        #expect(IgnoredAppsStore.ignoredOwnerNames(defaults: defaults).isEmpty)
        #expect(IgnoredAppsStore.toggle("", defaults: defaults) == false)
    }
}

@Suite("Window classifier ignored apps")
struct WindowClassifierIgnoredAppsTests {
    @Test("excludes user-ignored owners that would otherwise be eligible")
    func excludesIgnoredOwner() {
        let (eligibility, reason) = WindowClassifier.classify(
            ownerName: "Safari",
            layer: 0,
            isOnscreen: true,
            frame: RectDTO(x: 0, y: 0, width: 800, height: 600),
            onCurrentSpace: true,
            ignoredOwnerNames: ["Safari"]
        )
        #expect(eligibility == .excluded)
        #expect(reason == "user-ignored")
    }

    @Test("system exclusion still wins over ignored list")
    func systemStillWins() {
        let (eligibility, reason) = WindowClassifier.classify(
            ownerName: "Dock",
            layer: 0,
            isOnscreen: true,
            frame: RectDTO(x: 0, y: 0, width: 800, height: 120),
            onCurrentSpace: true,
            ignoredOwnerNames: ["Dock"]
        )
        #expect(eligibility == .excluded)
        #expect(reason == "system-owner")
    }
}
