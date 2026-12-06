import Foundation

/// User-defined logical names for Spaces (TileKit-local; never renames Mission Control).
public struct SpaceIdentityStore: Equatable, Sendable, Codable {
    public var names: [String: String]

    public init(names: [String: String] = [:]) {
        self.names = names
    }

    public init(fileURL: URL) {
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(SpaceIdentityStore.self, from: data)
        {
            self = decoded
        } else {
            self.names = [:]
        }
    }

    public static var defaultURL: URL {
        RuntimePaths.supportDirectory.appendingPathComponent("space-names.json")
    }

    public static func load(from url: URL = defaultURL) throws -> SpaceIdentityStore {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return SpaceIdentityStore()
        }
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(SpaceIdentityStore.self, from: data)
    }

    public static func loadOrEmpty(from url: URL = defaultURL) -> SpaceIdentityStore {
        (try? load(from: url)) ?? SpaceIdentityStore()
    }

    public mutating func setName(_ name: String?, for spaceID: UInt64) {
        let key = String(spaceID)
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if trimmed.isEmpty {
            names.removeValue(forKey: key)
        } else {
            names[key] = trimmed
        }
    }

    public func name(for spaceID: UInt64) -> String? {
        names[String(spaceID)]
    }

    public func displayTitle(spaceID: UInt64?, fallbackIndex: Int?) -> String {
        if let spaceID, let named = name(for: spaceID) {
            return named
        }
        if let fallbackIndex {
            return "Desktop \(fallbackIndex)"
        }
        if let spaceID {
            return "Space \(spaceID)"
        }
        return "Current Space"
    }

    public func save(to url: URL = defaultURL) throws {
        try RuntimePaths.ensureSupportDirectory()
        let data = try JSONEncoder().encode(self)
        try data.write(to: url, options: .atomic)
    }
}
