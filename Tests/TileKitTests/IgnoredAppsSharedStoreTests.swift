import Foundation
import Testing
@testable import TileKit

@Suite("Ignored apps shared file (app + daemon)")
struct IgnoredAppsSharedStoreTests {
    @Test("app and daemon domains both see the same ignored list via Application Support")
    func sharedFileRoundTrip() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("tilekit-ignored-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let file = dir.appendingPathComponent("ignored-apps.json")
        #expect(IgnoredAppsStore.ignoredOwnerNames(fileURL: file).isEmpty)
        IgnoredAppsStore.setIgnored("Grok Build", ignored: true, fileURL: file)
        #expect(IgnoredAppsStore.isIgnored("Grok Build", fileURL: file))
        #expect(FileManager.default.fileExists(atPath: file.path))
        #expect(IgnoredAppsStore.ignoredOwnerNames(fileURL: file) == ["Grok Build"])
    }
}
