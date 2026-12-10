import Foundation

public enum UndoTransactionOutcome: String, Codable, Sendable, Equatable {
    case succeeded
    case failed
    case undone
}

public enum UndoTransactionKind: String, Codable, Sendable, Equatable {
    case layout
    case windowOp
}

/// One apply (or off) that can be reversed for a specific Space.
public struct UndoTransaction: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var createdAt: Date
    public var spaceIDs: [UInt64]
    public var displayID: UInt32?
    public var kind: UndoTransactionKind
    public var previousLayout: String?
    public var previousPolicy: String?
    public var previousFrames: [UInt32: LayoutRect]
    public var appliedLayout: String?
    public var appliedGap: Double?
    public var appliedRatio: Double?
    public var previousMainPin: MainWindowPin?
    public var appliedMainPin: MainWindowPin?
    public var outcome: UndoTransactionOutcome

    public init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        spaceIDs: [UInt64],
        displayID: UInt32? = nil,
        kind: UndoTransactionKind = .layout,
        previousLayout: String? = nil,
        previousPolicy: String? = nil,
        previousFrames: [UInt32: LayoutRect],
        appliedLayout: String? = nil,
        appliedGap: Double? = nil,
        appliedRatio: Double? = nil,
        previousMainPin: MainWindowPin? = nil,
        appliedMainPin: MainWindowPin? = nil,
        outcome: UndoTransactionOutcome = .succeeded
    ) {
        self.id = id
        self.createdAt = createdAt
        self.spaceIDs = spaceIDs
        self.displayID = displayID
        self.kind = kind
        self.previousLayout = previousLayout
        self.previousPolicy = previousPolicy
        self.previousFrames = previousFrames
        self.appliedLayout = appliedLayout
        self.appliedGap = appliedGap
        self.appliedRatio = appliedRatio
        self.previousMainPin = previousMainPin
        self.appliedMainPin = appliedMainPin
        self.outcome = outcome
    }

    public static func make(
        spaceIDs: [UInt64],
        previousFrames: [UInt32: LayoutRect],
        appliedLayout: String?,
        previousPolicy: String?,
        previousLayout: String? = nil,
        appliedGap: Double? = nil,
        appliedRatio: Double? = nil,
        kind: UndoTransactionKind = .layout,
        previousMainPin: MainWindowPin? = nil,
        appliedMainPin: MainWindowPin? = nil
    ) -> UndoTransaction {
        UndoTransaction(
            spaceIDs: spaceIDs,
            kind: kind,
            previousLayout: previousLayout,
            previousPolicy: previousPolicy,
            previousFrames: previousFrames,
            appliedLayout: appliedLayout,
            appliedGap: appliedGap,
            appliedRatio: appliedRatio,
            previousMainPin: previousMainPin,
            appliedMainPin: appliedMainPin,
            outcome: .succeeded
        )
    }

    public var primarySpaceID: UInt64? { spaceIDs.first }

    public var displayName: String {
        switch kind {
        case .windowOp:
            return appliedLayout.map { L10n.t(.undoWindowOpNamed, $0) } ?? L10n.t(.undoWindowOp)
        case .layout:
            if let appliedLayout,
               let kind = LayoutKind(rawValue: appliedLayout)
            {
                return LayoutIntent.from(kind: kind, config: LayoutConfig()).displayLabel
            }
            return appliedLayout ?? L10n.t(.undoLayoutFallback)
        }
    }

    private enum CodingKeys: String, CodingKey {
        case id, createdAt, spaceIDs, displayID, kind
        case previousLayout, previousPolicy, previousFrames
        case appliedLayout, appliedGap, appliedRatio
        case previousMainPin, appliedMainPin, outcome
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        spaceIDs = try c.decode([UInt64].self, forKey: .spaceIDs)
        displayID = try c.decodeIfPresent(UInt32.self, forKey: .displayID)
        kind = try c.decodeIfPresent(UndoTransactionKind.self, forKey: .kind) ?? .layout
        previousLayout = try c.decodeIfPresent(String.self, forKey: .previousLayout)
        previousPolicy = try c.decodeIfPresent(String.self, forKey: .previousPolicy)
        previousFrames = try c.decode([UInt32: LayoutRect].self, forKey: .previousFrames)
        appliedLayout = try c.decodeIfPresent(String.self, forKey: .appliedLayout)
        appliedGap = try c.decodeIfPresent(Double.self, forKey: .appliedGap)
        appliedRatio = try c.decodeIfPresent(Double.self, forKey: .appliedRatio)
        previousMainPin = try c.decodeIfPresent(MainWindowPin.self, forKey: .previousMainPin)
        appliedMainPin = try c.decodeIfPresent(MainWindowPin.self, forKey: .appliedMainPin)
        outcome = try c.decode(UndoTransactionOutcome.self, forKey: .outcome)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encode(spaceIDs, forKey: .spaceIDs)
        try c.encodeIfPresent(displayID, forKey: .displayID)
        try c.encode(kind, forKey: .kind)
        try c.encodeIfPresent(previousLayout, forKey: .previousLayout)
        try c.encodeIfPresent(previousPolicy, forKey: .previousPolicy)
        try c.encode(previousFrames, forKey: .previousFrames)
        try c.encodeIfPresent(appliedLayout, forKey: .appliedLayout)
        try c.encodeIfPresent(appliedGap, forKey: .appliedGap)
        try c.encodeIfPresent(appliedRatio, forKey: .appliedRatio)
        try c.encodeIfPresent(previousMainPin, forKey: .previousMainPin)
        try c.encodeIfPresent(appliedMainPin, forKey: .appliedMainPin)
        try c.encode(outcome, forKey: .outcome)
    }
}

private struct SpaceUndoFile: Codable, Equatable, Sendable {
    var transactions: [UndoTransaction]
}

/// Bounded per-Space undo history persisted under Application Support.
public struct SpaceUndoHistory: Equatable, Sendable {
    public var directoryURL: URL
    public var maxPerSpace: Int
    public private(set) var transactions: [UndoTransaction]

    public init(directoryURL: URL? = nil, maxPerSpace: Int = 10) {
        self.directoryURL = directoryURL ?? UndoStore.directoryURL
        self.maxPerSpace = max(1, maxPerSpace)
        self.transactions = []
    }

    public var fileURL: URL {
        directoryURL.appendingPathComponent("undo-history.json", isDirectory: false)
    }

    public static func loadOrEmpty(directoryURL: URL? = nil, maxPerSpace: Int = 10) -> SpaceUndoHistory {
        var history = SpaceUndoHistory(directoryURL: directoryURL, maxPerSpace: maxPerSpace)
        try? history.reload()
        return history
    }

    public mutating func reload() throws {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            transactions = []
            return
        }
        let data = try Data(contentsOf: fileURL)
        let file = try JSONDecoder().decode(SpaceUndoFile.self, from: data)
        transactions = file.transactions
    }

    public func save() throws {
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let file = SpaceUndoFile(transactions: transactions)
        let data = try JSONEncoder().encode(file)
        try data.write(to: fileURL, options: .atomic)
    }

    public mutating func append(_ transaction: UndoTransaction) throws {
        transactions.append(transaction)
        trim()
        try save()
        // Keep legacy single-slot file in sync for successful applies only.
        guard transaction.outcome == .succeeded else { return }
        try UndoStore.save(
            UndoSnapshot(
                createdAt: transaction.createdAt,
                spaceIDs: transaction.spaceIDs,
                frames: transaction.previousFrames
            )
        )
    }

    public mutating func markUndone(id: UUID) throws {
        guard let index = transactions.firstIndex(where: { $0.id == id }) else { return }
        transactions[index].outcome = .undone
        try save()
    }

    public func list(for spaceID: UInt64) -> [UndoTransaction] {
        transactions
            .filter { $0.spaceIDs.contains(spaceID) && $0.outcome == .succeeded }
            .sorted { $0.createdAt > $1.createdAt }
    }

    public func listAll(limit: Int = 50) -> [UndoTransaction] {
        Array(
            transactions
                .sorted { $0.createdAt > $1.createdAt }
                .prefix(limit)
        )
    }

    public func latest(for spaceID: UInt64) -> UndoTransaction? {
        list(for: spaceID).first
    }

    public func transaction(id: UUID) -> UndoTransaction? {
        transactions.first { $0.id == id }
    }

    /// Windows that still exist, belong to the transaction Space, and appear in the snapshot.
    public static func revalidate(
        transaction: UndoTransaction,
        windows: [WindowInfo],
        currentSpaceIDs: [UInt64]
    ) -> [WindowInfo] {
        let spaceOK = !transaction.spaceIDs.isEmpty
            && transaction.spaceIDs.contains(where: { currentSpaceIDs.contains($0) })
        guard spaceOK else { return [] }
        return windows.filter { window in
            guard transaction.previousFrames[window.id] != nil else { return false }
            if let onSpace = window.onCurrentSpace {
                return onSpace
            }
            // Unknown membership: only accept if Space discovery listed an intersection.
            if let ids = window.spaceIDs {
                return ids.contains(where: { transaction.spaceIDs.contains($0) })
            }
            return true
        }
    }

    private mutating func trim() {
        var kept: [UndoTransaction] = []
        var counts: [UInt64: Int] = [:]
        for tx in transactions.sorted(by: { $0.createdAt > $1.createdAt }) {
            let space = tx.primarySpaceID ?? 0
            let count = counts[space, default: 0]
            if count < maxPerSpace {
                kept.append(tx)
                counts[space] = count + 1
            }
        }
        transactions = kept.sorted { $0.createdAt < $1.createdAt }
    }
}
