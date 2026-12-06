import Foundation

public enum EmptyCellBehavior: String, Codable, Equatable, Sendable, CaseIterable {
    /// Leave the cell empty when its assigned app is missing.
    case leaveEmpty
    /// Fill empty cells from leftover (unassigned) windows.
    case fillFromOverflow
}

public enum DeskOverflowBehavior: String, Codable, Equatable, Sendable, CaseIterable {
    /// Extra windows stay where they are (not tiled by this recipe).
    case leaveUntiled
}

/// One cell assignment inside a composed desk.
public struct DeskRecipeSlot: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    /// Stable cell index in layout order (0-based).
    public var cellIndex: Int
    public var ownerName: String
    /// Preferred stable identity (macOS bundle id).
    public var bundleID: String?
    public var zone: String
    /// Ephemeral hint only — never required for recall.
    public var windowID: UInt32?

    public init(
        id: UUID = UUID(),
        cellIndex: Int = 0,
        ownerName: String,
        bundleID: String? = nil,
        zone: String = "cell",
        windowID: UInt32? = nil
    ) {
        self.id = id
        self.cellIndex = cellIndex
        self.ownerName = ownerName
        self.bundleID = bundleID
        self.zone = zone
        self.windowID = windowID
    }

    enum CodingKeys: String, CodingKey {
        case id, cellIndex, ownerName, bundleID, zone, windowID
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        cellIndex = try container.decodeIfPresent(Int.self, forKey: .cellIndex) ?? 0
        ownerName = try container.decode(String.self, forKey: .ownerName)
        bundleID = try container.decodeIfPresent(String.self, forKey: .bundleID)
        zone = try container.decodeIfPresent(String.self, forKey: .zone) ?? "cell"
        windowID = try container.decodeIfPresent(UInt32.self, forKey: .windowID)
    }
}

/// Named, recallable desk composition (layout + main app + per-cell apps).
public struct DeskRecipe: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var layout: String
    public var mainApp: String?
    public var mainBundleID: String?
    public var gap: Double?
    public var ratio: Double?
    public var padding: Double?
    public var spaceID: UInt64?
    public var displayID: UInt32?
    public var emptyCellBehavior: EmptyCellBehavior
    public var overflowBehavior: DeskOverflowBehavior
    public var slots: [DeskRecipeSlot]
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        layout: String,
        mainApp: String? = nil,
        mainBundleID: String? = nil,
        gap: Double? = nil,
        ratio: Double? = nil,
        padding: Double? = nil,
        spaceID: UInt64? = nil,
        displayID: UInt32? = nil,
        emptyCellBehavior: EmptyCellBehavior = .leaveEmpty,
        overflowBehavior: DeskOverflowBehavior = .leaveUntiled,
        slots: [DeskRecipeSlot] = [],
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.layout = layout
        self.mainApp = mainApp
        self.mainBundleID = mainBundleID
        self.gap = gap
        self.ratio = ratio
        self.padding = padding
        self.spaceID = spaceID
        self.displayID = displayID
        self.emptyCellBehavior = emptyCellBehavior
        self.overflowBehavior = overflowBehavior
        self.slots = slots
        self.updatedAt = updatedAt
    }

    enum CodingKeys: String, CodingKey {
        case id, name, layout, mainApp, mainBundleID, gap, ratio, padding
        case spaceID, displayID, emptyCellBehavior, overflowBehavior, slots, updatedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try container.decode(String.self, forKey: .name)
        layout = try container.decode(String.self, forKey: .layout)
        mainApp = try container.decodeIfPresent(String.self, forKey: .mainApp)
        mainBundleID = try container.decodeIfPresent(String.self, forKey: .mainBundleID)
        gap = try container.decodeIfPresent(Double.self, forKey: .gap)
        ratio = try container.decodeIfPresent(Double.self, forKey: .ratio)
        padding = try container.decodeIfPresent(Double.self, forKey: .padding)
        spaceID = try container.decodeIfPresent(UInt64.self, forKey: .spaceID)
        displayID = try container.decodeIfPresent(UInt32.self, forKey: .displayID)
        emptyCellBehavior = try container.decodeIfPresent(EmptyCellBehavior.self, forKey: .emptyCellBehavior) ?? .leaveEmpty
        overflowBehavior = try container.decodeIfPresent(DeskOverflowBehavior.self, forKey: .overflowBehavior) ?? .leaveUntiled
        var slots = try container.decodeIfPresent([DeskRecipeSlot].self, forKey: .slots) ?? []
        // Legacy recipes omitted cellIndex — derive from array order.
        if slots.enumerated().contains(where: { $0.element.cellIndex == 0 && $0.offset > 0 })
            || (slots.count > 1 && Set(slots.map(\.cellIndex)).count == 1 && slots[0].cellIndex == 0) {
            slots = slots.enumerated().map { index, slot in
                var copy = slot
                copy.cellIndex = index
                return copy
            }
        }
        self.slots = slots.sorted { $0.cellIndex < $1.cellIndex }
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
    }

    public var layoutKind: LayoutKind? { LayoutKind(rawValue: layout) }

    public var layoutConfig: LayoutConfig {
        let pad = padding ?? 0
        return LayoutConfig(
            gap: gap ?? 8,
            padding: LayoutEdgeInsets(top: pad, left: pad, bottom: pad, right: pad),
            mainRatio: ratio ?? 0.6
        )
    }

    public var intent: LayoutIntent {
        if let kind = layoutKind {
            return LayoutIntent.from(kind: kind, config: layoutConfig)
        }
        return LayoutIntent.main(edge: .left, ratio: ratio ?? 0.6, mainApp: mainApp)
    }

    public func normalizedSlots() -> [DeskRecipeSlot] {
        slots.enumerated().map { index, slot in
            var copy = slot
            if copy.cellIndex < 0 { copy.cellIndex = index }
            return copy
        }
        .sorted { $0.cellIndex < $1.cellIndex }
    }
}

public struct DeskRecipeStore: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 2

    public var schemaVersion: Int
    public var recipes: [DeskRecipe]

    public init(schemaVersion: Int = DeskRecipeStore.currentSchemaVersion, recipes: [DeskRecipe] = []) {
        self.schemaVersion = schemaVersion
        self.recipes = recipes
    }

    enum CodingKeys: String, CodingKey {
        case schemaVersion, recipes
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        recipes = try container.decodeIfPresent([DeskRecipe].self, forKey: .recipes) ?? []
    }

    public static var defaultURL: URL {
        RuntimePaths.supportDirectory.appendingPathComponent("desk-recipes.json")
    }

    public static func loadOrEmpty(from url: URL = defaultURL) -> DeskRecipeStore {
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url)
        else {
            return DeskRecipeStore()
        }
        return decodeMigrating(data)
    }

    public static func decodeMigrating(_ data: Data) -> DeskRecipeStore {
        let decoder = JSONDecoder()
        if var store = try? decoder.decode(DeskRecipeStore.self, from: data) {
            store.migrateInPlace()
            return store
        }
        // Extremely old payloads that only decode as a bare recipe array.
        if let recipes = try? decoder.decode([DeskRecipe].self, from: data) {
            var store = DeskRecipeStore(schemaVersion: 1, recipes: recipes)
            store.migrateInPlace()
            return store
        }
        return DeskRecipeStore()
    }

    public mutating func migrateInPlace() {
        if schemaVersion < 2 {
            for index in recipes.indices {
                recipes[index].slots = recipes[index].normalizedSlots()
            }
            schemaVersion = Self.currentSchemaVersion
        }
    }

    public func save(to url: URL = defaultURL) throws {
        try RuntimePaths.ensureSupportDirectory()
        var copy = self
        copy.schemaVersion = Self.currentSchemaVersion
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(copy)
        try data.write(to: url, options: .atomic)
    }

    public mutating func upsert(_ recipe: DeskRecipe) {
        var copy = recipe
        copy.updatedAt = Date()
        copy.slots = copy.normalizedSlots()
        if let index = recipes.firstIndex(where: { $0.id == copy.id }) {
            recipes[index] = copy
        } else if let index = recipes.firstIndex(where: {
            $0.name.localizedCaseInsensitiveCompare(copy.name) == .orderedSame
        }) {
            copy.id = recipes[index].id
            recipes[index] = copy
        } else {
            recipes.append(copy)
        }
        recipes.sort {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    public mutating func remove(id: UUID) {
        recipes.removeAll { $0.id == id }
    }

    @discardableResult
    public mutating func duplicate(id: UUID, newName: String) -> DeskRecipe? {
        guard let source = recipes.first(where: { $0.id == id }) else { return nil }
        var copy = source
        copy.id = UUID()
        copy.name = newName
        copy.updatedAt = Date()
        copy.slots = source.slots.map { slot in
            var s = slot
            s.id = UUID()
            return s
        }
        upsert(copy)
        return recipe(named: newName)
    }

    public func recipe(named name: String) -> DeskRecipe? {
        recipes.first { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }
    }
}
