import Foundation
import Testing
@testable import TileKit

@Suite("Ignore vs pinned main")
struct IgnoredPinnedAppPolicyTests {
    @Test("ignoring an owner excludes it from discovery classification")
    func ignoreExcludesFromClassifier() {
        let (eligibility, reason) = WindowClassifier.classify(
            ownerName: "Grok Build",
            layer: 0,
            isOnscreen: true,
            frame: RectDTO(x: 0, y: 0, width: 900, height: 700),
            onCurrentSpace: true,
            ignoredOwnerNames: ["Grok Build"]
        )
        #expect(eligibility == .excluded)
        #expect(reason == "user-ignored")
    }

    @Test("pin and ignore cannot both apply once ignore is set")
    func ignoreWinsOverEligibility() {
        // Daemon / discovery path: ignored owners never become eligible windows,
        // so a stale pin cannot keep them in the tiling set after refresh.
        let ignored = IgnoredAppsStore.ignoredOwnerNames(defaults: isolatedDefaults())
        #expect(!ignored.contains("Grok Build"))
        let defaults = isolatedDefaults()
        IgnoredAppsStore.setIgnored("Grok Build", ignored: true, defaults: defaults)
        #expect(IgnoredAppsStore.isIgnored("Grok Build", defaults: defaults))
        let (eligibility, _) = WindowClassifier.classify(
            ownerName: "Grok Build",
            layer: 0,
            isOnscreen: true,
            frame: RectDTO(x: 10, y: 10, width: 800, height: 600),
            onCurrentSpace: true,
            ignoredOwnerNames: IgnoredAppsStore.ignoredOwnerNames(defaults: defaults)
        )
        #expect(eligibility == .excluded)
    }

    private func isolatedDefaults() -> UserDefaults {
        let suite = "tilekit.tests.ignore-pin.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }
}
