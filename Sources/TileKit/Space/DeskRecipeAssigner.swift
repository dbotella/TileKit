import Foundation

/// Window candidate for desk composition (bundle id resolved by the caller).
public struct DeskRecipeWindowCandidate: Equatable, Sendable {
    public var windowID: UInt32
    public var ownerName: String
    public var bundleID: String?
    public var title: String?

    public init(windowID: UInt32, ownerName: String, bundleID: String? = nil, title: String? = nil) {
        self.windowID = windowID
        self.ownerName = ownerName
        self.bundleID = bundleID
        self.title = title
    }
}

public struct DeskRecipeCellAssignment: Equatable, Sendable {
    public var cellIndex: Int
    public var frame: LayoutRect
    public var windowID: UInt32?
    public var ownerName: String
    public var bundleID: String?
    public var missing: Bool

    public init(
        cellIndex: Int,
        frame: LayoutRect,
        windowID: UInt32?,
        ownerName: String,
        bundleID: String?,
        missing: Bool
    ) {
        self.cellIndex = cellIndex
        self.frame = frame
        self.windowID = windowID
        self.ownerName = ownerName
        self.bundleID = bundleID
        self.missing = missing
    }
}

public struct DeskRecipeAssignmentResult: Equatable, Sendable {
    public var assignments: [DeskRecipeCellAssignment]
    public var overflow: [UInt32]
    public var missingApps: [String]
    public var kind: LayoutKind

    public init(
        assignments: [DeskRecipeCellAssignment],
        overflow: [UInt32],
        missingApps: [String],
        kind: LayoutKind
    ) {
        self.assignments = assignments
        self.overflow = overflow
        self.missingApps = missingApps
        self.kind = kind
    }
}

/// Pure assignment of live windows into recipe cells + layout geometry.
public enum DeskRecipeAssigner {
    public static func cellFrames(
        kind: LayoutKind,
        cellCount: Int,
        workArea: LayoutRect,
        config: LayoutConfig
    ) -> [LayoutRect] {
        let count = max(1, cellCount)
        let placeholders = (0..<count).map { index in
            LayoutWindow(id: UInt32(index + 1), orderKey: UInt64(index))
        }
        let plan = LayoutEngine.compute(
            kind: kind,
            workArea: workArea,
            windows: placeholders,
            config: config
        )
        return plan.orderedIDs.compactMap { plan.frames[$0] }
    }

    public static func assign(
        recipe: DeskRecipe,
        windows: [DeskRecipeWindowCandidate],
        workArea: LayoutRect,
        config: LayoutConfig? = nil
    ) -> DeskRecipeAssignmentResult {
        let kind = recipe.layoutKind ?? .columns
        let slots = recipe.normalizedSlots()
        let cellCount = max(slots.count, 1)
        let layoutConfig = config ?? recipe.layoutConfig
        let frames = cellFrames(
            kind: kind,
            cellCount: cellCount,
            workArea: workArea,
            config: layoutConfig
        )

        var pool = windows
        var assignments: [DeskRecipeCellAssignment] = []
        var missingApps: [String] = []

        for (offset, slot) in slots.enumerated() {
            let frame = offset < frames.count ? frames[offset] : (frames.last ?? workArea)
            if let matchIndex = firstMatchIndex(in: pool, slot: slot) {
                let match = pool.remove(at: matchIndex)
                assignments.append(
                    DeskRecipeCellAssignment(
                        cellIndex: slot.cellIndex,
                        frame: frame,
                        windowID: match.windowID,
                        ownerName: match.ownerName,
                        bundleID: match.bundleID ?? slot.bundleID,
                        missing: false
                    )
                )
            } else {
                missingApps.append(slot.ownerName)
                assignments.append(
                    DeskRecipeCellAssignment(
                        cellIndex: slot.cellIndex,
                        frame: frame,
                        windowID: nil,
                        ownerName: slot.ownerName,
                        bundleID: slot.bundleID,
                        missing: true
                    )
                )
            }
        }

        if recipe.emptyCellBehavior == .fillFromOverflow {
            for index in assignments.indices where assignments[index].windowID == nil {
                guard !pool.isEmpty else { break }
                let fill = pool.removeFirst()
                assignments[index].windowID = fill.windowID
                assignments[index].ownerName = fill.ownerName
                assignments[index].bundleID = fill.bundleID
                assignments[index].missing = false
                if let missIndex = missingApps.firstIndex(of: assignments[index].ownerName) {
                    // Keep original missing label only if still relevant — drop when filled.
                    _ = missIndex
                }
            }
            // Rebuild missing list after fill.
            missingApps = assignments.compactMap { $0.missing ? $0.ownerName : nil }
        }

        let overflow: [UInt32]
        switch recipe.overflowBehavior {
        case .leaveUntiled:
            overflow = pool.map(\.windowID)
        }

        return DeskRecipeAssignmentResult(
            assignments: assignments,
            overflow: overflow,
            missingApps: missingApps,
            kind: kind
        )
    }

    private static func firstMatchIndex(in pool: [DeskRecipeWindowCandidate], slot: DeskRecipeSlot) -> Int? {
        if let bundleID = slot.bundleID, !bundleID.isEmpty {
            if let index = pool.firstIndex(where: { $0.bundleID == bundleID }) {
                return index
            }
        }
        return pool.firstIndex {
            $0.ownerName.localizedCaseInsensitiveCompare(slot.ownerName) == .orderedSame
        }
    }
}
