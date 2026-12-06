import Foundation

/// Per-Space tiling preferences (gap, ratio, last chosen layout, main app / pin).
public struct SpaceLayoutConfig: Codable, Equatable, Sendable {
    public var gap: Double?
    public var ratio: Double?
    public var preferredLayout: String?
    /// CGWindow owner name for the primary pane (e.g. "Cursor", "Ghostty").
    public var mainApp: String?
    /// Window-level pin (0.18). Belongs to this Space.
    public var mainPin: MainWindowPin?
    public var updatedAt: Date

    public init(
        gap: Double? = nil,
        ratio: Double? = nil,
        preferredLayout: String? = nil,
        mainApp: String? = nil,
        mainPin: MainWindowPin? = nil,
        updatedAt: Date = Date()
    ) {
        self.gap = gap
        self.ratio = ratio
        self.preferredLayout = preferredLayout
        self.mainApp = mainApp
        self.mainPin = mainPin
        self.updatedAt = updatedAt
    }
}

/// Persists layout preferences keyed by Space ID under Application Support.
public struct SpaceConfigStore: Codable, Equatable, Sendable {
    public var configs: [String: SpaceLayoutConfig]

    public init(configs: [String: SpaceLayoutConfig] = [:]) {
        self.configs = configs
    }

    public static var defaultURL: URL {
        RuntimePaths.supportDirectory.appendingPathComponent("space-configs.json")
    }

    public static func load(from url: URL = defaultURL) throws -> SpaceConfigStore {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return SpaceConfigStore()
        }
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(SpaceConfigStore.self, from: data)
    }

    public static func loadOrEmpty(from url: URL = defaultURL) -> SpaceConfigStore {
        (try? load(from: url)) ?? SpaceConfigStore()
    }

    public func config(for spaceID: UInt64) -> SpaceLayoutConfig? {
        configs[String(spaceID)]
    }

    public mutating func set(_ config: SpaceLayoutConfig, for spaceID: UInt64) {
        var copy = config
        copy.updatedAt = Date()
        configs[String(spaceID)] = copy
    }

    public mutating func update(
        spaceID: UInt64,
        gap: Double? = nil,
        ratio: Double? = nil,
        preferredLayout: String? = nil,
        mainApp: String? = nil,
        clearMainApp: Bool = false,
        mainPin: MainWindowPin? = nil,
        clearMainPin: Bool = false
    ) {
        var current = config(for: spaceID) ?? SpaceLayoutConfig()
        if let gap { current.gap = gap }
        if let ratio { current.ratio = ratio }
        if let preferredLayout { current.preferredLayout = preferredLayout }
        if clearMainApp {
            current.mainApp = nil
        } else if let mainApp {
            let trimmed = mainApp.trimmingCharacters(in: .whitespacesAndNewlines)
            current.mainApp = trimmed.isEmpty ? nil : trimmed
        }
        if clearMainPin {
            current.mainPin = nil
        } else if let mainPin {
            current.mainPin = mainPin
        }
        set(current, for: spaceID)
    }

    public func save(to url: URL = defaultURL) throws {
        try RuntimePaths.ensureSupportDirectory()
        let data = try JSONEncoder().encode(self)
        try data.write(to: url, options: .atomic)
    }
}
