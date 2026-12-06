import Foundation

public struct UndoSnapshot: Codable, Equatable, Sendable {
    public var createdAt: Date
    public var spaceIDs: [UInt64]
    public var frames: [UInt32: LayoutRect]

    public init(createdAt: Date = Date(), spaceIDs: [UInt64], frames: [UInt32: LayoutRect]) {
        self.createdAt = createdAt
        self.spaceIDs = spaceIDs
        self.frames = frames
    }
}

public enum UndoStore {
    public static var directoryURL: URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return home
            .appendingPathComponent("Library/Application Support/TileKit", isDirectory: true)
    }

    public static var snapshotURL: URL {
        directoryURL.appendingPathComponent("last-undo.json", isDirectory: false)
    }

    public static func save(_ snapshot: UndoSnapshot) throws {
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(snapshot)
        try data.write(to: snapshotURL, options: .atomic)
    }

    public static func load() throws -> UndoSnapshot? {
        let url = snapshotURL
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(UndoSnapshot.self, from: data)
    }

    public static func clear() throws {
        let url = snapshotURL
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }
}
