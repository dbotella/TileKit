import Foundation

/// Local-only counters for wheel / snap gestures (no network). Path under Application Support.
public struct GestureUsageJournal: Equatable, Sendable, Codable {
    public var counts: [String: Int]
    public var updatedAt: Date

    public init(counts: [String: Int] = [:], updatedAt: Date = Date()) {
        self.counts = counts
        self.updatedAt = updatedAt
    }

    public static var directoryURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return base.appendingPathComponent("TileKit", isDirectory: true)
    }

    public static var fileURL: URL {
        directoryURL.appendingPathComponent("gesture-usage.json", isDirectory: false)
    }

    public static func loadOrEmpty() -> GestureUsageJournal {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode(GestureUsageJournal.self, from: data)
        else {
            return GestureUsageJournal()
        }
        return decoded
    }

    public mutating func record(_ key: String) {
        counts[key, default: 0] += 1
        updatedAt = Date()
        try? save()
    }

    public func save() throws {
        try FileManager.default.createDirectory(at: Self.directoryURL, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(self)
        try data.write(to: Self.fileURL, options: .atomic)
    }
}
