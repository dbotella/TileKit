import Foundation

/// Application → zone assignment inside a named profile.
public struct ProfileAssignment: Codable, Equatable, Sendable {
    public var app: String
    public var zone: String

    public init(app: String, zone: String) {
        self.app = app
        self.zone = zone
    }
}

/// Named, declarative configuration: layout + policy + parameters + optional app zones.
/// Stored as JSON under Application Support; not compiled into TileKit.
public struct LayoutProfile: Codable, Equatable, Sendable {
    public var name: String
    public var layout: String
    public var mode: ManagementPolicy
    public var ratio: Double?
    public var gap: Double?
    public var padding: Double?
    public var assignments: [ProfileAssignment]

    public init(
        name: String,
        layout: String,
        mode: ManagementPolicy = .once,
        ratio: Double? = nil,
        gap: Double? = nil,
        padding: Double? = nil,
        assignments: [ProfileAssignment] = []
    ) {
        self.name = name
        self.layout = layout
        self.mode = mode
        self.ratio = ratio
        self.gap = gap
        self.padding = padding
        self.assignments = assignments
    }

    public var layoutKind: LayoutKind? {
        LayoutRegistry.kind(id: layout)
    }

    public var layoutConfig: LayoutConfig {
        let pad = padding ?? 0
        return LayoutConfig(
            gap: gap ?? 0,
            padding: LayoutEdgeInsets(top: pad, left: pad, bottom: pad, right: pad),
            mainRatio: ratio ?? 0.6
        )
    }
}

public enum ProfileStore {
    public static var directoryURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/TileKit/profiles", isDirectory: true)
    }

    public static func ensureDirectory() throws {
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
    }

    public static func list() throws -> [LayoutProfile] {
        try ensureDirectory()
        let urls = try FileManager.default.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: nil
        ).filter { $0.pathExtension == "json" }
        return try urls.compactMap { url in
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode(LayoutProfile.self, from: data)
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    public static func load(name: String) throws -> LayoutProfile? {
        try ensureDirectory()
        let url = directoryURL.appendingPathComponent("\(name).json")
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(LayoutProfile.self, from: data)
    }

    public static func save(_ profile: LayoutProfile) throws {
        try ensureDirectory()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(profile)
        let url = directoryURL.appendingPathComponent("\(profile.name).json")
        try data.write(to: url, options: .atomic)
    }

    /// Seeds example profiles if the directory is empty (does not overwrite).
    public static func seedExamplesIfNeeded() throws {
        try ensureDirectory()
        let existing = try FileManager.default.contentsOfDirectory(atPath: directoryURL.path)
        guard existing.filter({ $0.hasSuffix(".json") }).isEmpty else { return }

        let examples = [
            LayoutProfile(
                name: "development",
                layout: "main-left",
                mode: .dynamic,
                ratio: 0.65,
                gap: 8,
                padding: 10,
                assignments: [
                    ProfileAssignment(app: "Cursor", zone: "main"),
                    ProfileAssignment(app: "Ghostty", zone: "secondary-top"),
                    ProfileAssignment(app: "Safari", zone: "secondary-bottom"),
                ]
            ),
            LayoutProfile(
                name: "infrastructure",
                layout: "columns",
                mode: .once,
                gap: 8,
                padding: 0,
                assignments: []
            ),
            LayoutProfile(
                name: "research",
                layout: "bsp",
                mode: .dynamic,
                ratio: 0.5,
                gap: 10,
                padding: 8,
                assignments: []
            ),
        ]
        for profile in examples {
            try save(profile)
        }
    }
}
