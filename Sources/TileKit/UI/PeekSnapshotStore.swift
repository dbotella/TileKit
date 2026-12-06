import Foundation

/// Durable peek/restore safety net. If real frames were moved and the app dies,
/// the next launch restores from this file then deletes it.
public struct PeekSnapshotStore: Equatable, Sendable, Codable {
    public struct Entry: Equatable, Sendable, Codable {
        public var windowID: UInt32
        public var pid: Int32
        public var frame: LayoutRect

        public init(windowID: UInt32, pid: Int32, frame: LayoutRect) {
            self.windowID = windowID
            self.pid = pid
            self.frame = frame
        }
    }

    public var entries: [Entry]
    public var createdAt: Date

    public init(entries: [Entry] = [], createdAt: Date = Date()) {
        self.entries = entries
        self.createdAt = createdAt
    }

    public static var fileURL: URL {
        GestureUsageJournal.directoryURL.appendingPathComponent("peek-snapshot.json", isDirectory: false)
    }

    public static func from(snapshot: [UInt32: (pid: pid_t, frame: LayoutRect)]) -> PeekSnapshotStore {
        PeekSnapshotStore(
            entries: snapshot.map { PeekSnapshotStore.Entry(windowID: $0.key, pid: $0.value.pid, frame: $0.value.frame) }
                .sorted { $0.windowID < $1.windowID }
        )
    }

    public func asSnapshot() -> [UInt32: (pid: pid_t, frame: LayoutRect)] {
        Dictionary(uniqueKeysWithValues: entries.map { ($0.windowID, (pid: $0.pid, frame: $0.frame)) })
    }

    public func save() throws {
        try FileManager.default.createDirectory(
            at: GestureUsageJournal.directoryURL,
            withIntermediateDirectories: true
        )
        let data = try JSONEncoder().encode(self)
        try data.write(to: Self.fileURL, options: .atomic)
    }

    public static func loadIfPresent() -> PeekSnapshotStore? {
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode(PeekSnapshotStore.self, from: data),
              !decoded.entries.isEmpty
        else {
            return nil
        }
        return decoded
    }

    public static func clear() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}
