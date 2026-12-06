import Foundation
import Testing
@testable import TileKit

@Suite("Gesture usage journal")
struct GestureUsageJournalTests {
    @Test("records and persists counts")
    func records() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("tilekit-gesture-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        var journal = GestureUsageJournal()
        journal.record("wheel.begin")
        journal.record("wheel.begin")
        journal.record("wheel.peek")
        #expect(journal.counts["wheel.begin"] == 2)
        #expect(journal.counts["wheel.peek"] == 1)

        let url = dir.appendingPathComponent("gesture-usage.json")
        let data = try JSONEncoder().encode(journal)
        try data.write(to: url)
        let loaded = try JSONDecoder().decode(GestureUsageJournal.self, from: Data(contentsOf: url))
        #expect(loaded.counts["wheel.begin"] == 2)
    }
}
