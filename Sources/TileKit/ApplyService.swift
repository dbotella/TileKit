import Foundation

public struct ApplyReport: Codable, Equatable, Sendable {
    public var kind: String
    public var mode: String
    public var spaceCapability: SpaceCapability
    public var currentSpaceIDs: [UInt64]
    public var workArea: LayoutRect
    public var applied: [FrameApplyResult]
    public var rolledBack: Bool
    public var detail: String?

    public init(
        kind: String,
        mode: String,
        spaceCapability: SpaceCapability,
        currentSpaceIDs: [UInt64],
        workArea: LayoutRect,
        applied: [FrameApplyResult],
        rolledBack: Bool,
        detail: String?
    ) {
        self.kind = kind
        self.mode = mode
        self.spaceCapability = spaceCapability
        self.currentSpaceIDs = currentSpaceIDs
        self.workArea = workArea
        self.applied = applied
        self.rolledBack = rolledBack
        self.detail = detail
    }
}

public enum ApplyError: Error, Equatable, Sendable {
    case spaceMembershipUnsupported(String)
    case accessibilityNotTrusted
    case noEligibleWindows
    case nothingToUndo
}

public enum ApplyService {
    public struct Options: Equatable, Sendable {
        public var kind: LayoutKind
        public var once: Bool
        public var config: LayoutConfig
        public var preference: MainWindowPreference

        public init(
            kind: LayoutKind,
            once: Bool,
            config: LayoutConfig,
            preference: MainWindowPreference = MainWindowPreference()
        ) {
            self.kind = kind
            self.once = once
            self.config = config
            self.preference = preference
        }
    }

    @MainActor
    public static func apply(options: Options) throws -> ApplyReport {
        guard options.once else {
            // Dynamic mode is intentionally not implemented yet — BSP topology is ready.
            throw ApplyError.spaceMembershipUnsupported("dynamic mode requires the daemon (not implemented)")
        }

        let accessibility = AccessibilityTrust.report(prompt: false)
        guard accessibility.trusted else {
            throw ApplyError.accessibilityNotTrusted
        }

        let spaces = SpaceDiscovery.discover()
        guard spaces.capability == .supported else {
            throw ApplyError.spaceMembershipUnsupported(spaces.detail ?? "Space discovery unsupported")
        }

        let currentSpaceIDs = SpaceDiscovery.currentSpaceIDs(from: spaces)
        let windowsReport = WindowDiscovery.discover(spaces: spaces)
        let eligible = windowsReport.windows.filter {
            $0.eligibility == .eligible && $0.onCurrentSpace == true
        }
        guard !eligible.isEmpty else {
            throw ApplyError.noEligibleWindows
        }

        let displays = DisplayDiscovery.discover()
        let workArea = PreviewService.workAreaCG(from: displays)
        let preference = options.preference.mainApp == nil && options.preference.frontmostPID == nil
            ? MainWindowPreference.resolve(spaceID: currentSpaceIDs.first)
            : options.preference
        let layoutWindows = MainWindowOrdering.layoutWindows(from: eligible, preference: preference)
        let descriptor = LayoutRegistry.descriptor(for: options.kind)
        let plan = LayoutEngine.compute(
            kind: options.kind,
            workArea: workArea,
            windows: layoutWindows,
            config: options.config
        )

        // Float / unmanaged: registry says no mutation — succeed without touching windows.
        if !descriptor.mutatesWindows {
            return ApplyReport(
                kind: options.kind.rawValue,
                mode: "once",
                spaceCapability: spaces.capability,
                currentSpaceIDs: currentSpaceIDs,
                workArea: workArea,
                applied: [],
                rolledBack: false,
                detail: "Layout '\(options.kind.rawValue)' does not mutate windows."
            )
        }

        let snapshotFrames = Dictionary(uniqueKeysWithValues: eligible.map {
            ($0.id, LayoutRect(x: $0.frame.x, y: $0.frame.y, width: $0.frame.width, height: $0.frame.height))
        })

        let byID = Dictionary(uniqueKeysWithValues: eligible.map { ($0.id, $0) })
        var results: [FrameApplyResult] = []
        for id in plan.orderedIDs {
            guard let window = byID[id], let target = plan.frames[id] else { continue }
            let result = WindowFrameApplicator.apply(windowID: id, pid: window.pid, frame: target)
            results.append(result)
        }

        let failures = results.filter { !$0.success }
        if !failures.isEmpty {
            // Partial failure → rollback to snapshot. Do not leave a successful undo entry.
            _ = restore(snapshot: UndoSnapshot(spaceIDs: currentSpaceIDs, frames: snapshotFrames), windows: eligible)
            var history = SpaceUndoHistory.loadOrEmpty()
            var failedTx = UndoTransaction.make(
                spaceIDs: currentSpaceIDs,
                previousFrames: snapshotFrames,
                appliedLayout: options.kind.rawValue,
                previousPolicy: "unmanaged",
                appliedGap: options.config.gap,
                appliedRatio: options.config.mainRatio
            )
            failedTx.outcome = .failed
            try history.append(failedTx)
            return ApplyReport(
                kind: options.kind.rawValue,
                mode: "once",
                spaceCapability: spaces.capability,
                currentSpaceIDs: currentSpaceIDs,
                workArea: workArea,
                applied: results,
                rolledBack: true,
                detail: "Partial failure — restored previous frames (\(failures.count) failed)."
            )
        }

        var history = SpaceUndoHistory.loadOrEmpty()
        try history.append(
            UndoTransaction.make(
                spaceIDs: currentSpaceIDs,
                previousFrames: snapshotFrames,
                appliedLayout: options.kind.rawValue,
                previousPolicy: "unmanaged",
                appliedGap: options.config.gap,
                appliedRatio: options.config.mainRatio
            )
        )

        return ApplyReport(
            kind: options.kind.rawValue,
            mode: "once",
            spaceCapability: spaces.capability,
            currentSpaceIDs: currentSpaceIDs,
            workArea: workArea,
            applied: results,
            rolledBack: false,
            detail: nil
        )
    }

    /// Apply explicit window→frame map (Workspace Composer / desk recipes).
    /// Never launches apps. Missing window IDs are skipped.
    @MainActor
    public static func applyExplicitFrames(
        kind: LayoutKind,
        frames: [UInt32: LayoutRect],
        config: LayoutConfig
    ) throws -> ApplyReport {
        let accessibility = AccessibilityTrust.report(prompt: false)
        guard accessibility.trusted else {
            throw ApplyError.accessibilityNotTrusted
        }

        let spaces = SpaceDiscovery.discover()
        guard spaces.capability == .supported else {
            throw ApplyError.spaceMembershipUnsupported(spaces.detail ?? "Space discovery unsupported")
        }

        let currentSpaceIDs = SpaceDiscovery.currentSpaceIDs(from: spaces)
        let windowsReport = WindowDiscovery.discover(spaces: spaces)
        let eligible = windowsReport.windows.filter {
            $0.eligibility == .eligible && $0.onCurrentSpace == true
        }
        guard !eligible.isEmpty else {
            throw ApplyError.noEligibleWindows
        }

        let displays = DisplayDiscovery.discover()
        let workArea = PreviewService.workAreaCG(from: displays)
        let byID = Dictionary(uniqueKeysWithValues: eligible.map { ($0.id, $0) })
        let snapshotFrames = Dictionary(uniqueKeysWithValues: eligible.map {
            ($0.id, LayoutRect(x: $0.frame.x, y: $0.frame.y, width: $0.frame.width, height: $0.frame.height))
        })

        var results: [FrameApplyResult] = []
        for (id, target) in frames {
            guard let window = byID[id] else { continue }
            results.append(WindowFrameApplicator.apply(windowID: id, pid: window.pid, frame: target))
        }

        let failures = results.filter { !$0.success }
        if !failures.isEmpty {
            _ = restore(snapshot: UndoSnapshot(spaceIDs: currentSpaceIDs, frames: snapshotFrames), windows: eligible)
            var history = SpaceUndoHistory.loadOrEmpty()
            var failedTx = UndoTransaction.make(
                spaceIDs: currentSpaceIDs,
                previousFrames: snapshotFrames,
                appliedLayout: kind.rawValue,
                previousPolicy: "unmanaged",
                appliedGap: config.gap,
                appliedRatio: config.mainRatio
            )
            failedTx.outcome = .failed
            try history.append(failedTx)
            return ApplyReport(
                kind: kind.rawValue,
                mode: "once",
                spaceCapability: spaces.capability,
                currentSpaceIDs: currentSpaceIDs,
                workArea: workArea,
                applied: results,
                rolledBack: true,
                detail: "Partial failure — restored previous frames (\(failures.count) failed)."
            )
        }

        var history = SpaceUndoHistory.loadOrEmpty()
        try history.append(
            UndoTransaction.make(
                spaceIDs: currentSpaceIDs,
                previousFrames: snapshotFrames,
                appliedLayout: kind.rawValue,
                previousPolicy: "unmanaged",
                appliedGap: config.gap,
                appliedRatio: config.mainRatio
            )
        )

        return ApplyReport(
            kind: kind.rawValue,
            mode: "once",
            spaceCapability: spaces.capability,
            currentSpaceIDs: currentSpaceIDs,
            workArea: workArea,
            applied: results,
            rolledBack: false,
            detail: frames.isEmpty ? "No frames to apply." : nil
        )
    }

    @MainActor
    public static func undo(
        spaceID: UInt64? = nil,
        transactionID: UUID? = nil
    ) throws -> ApplyReport {
        var history = SpaceUndoHistory.loadOrEmpty()
        let transaction = try resolveTransaction(
            history: history,
            spaceID: spaceID,
            transactionID: transactionID
        )

        let accessibility = AccessibilityTrust.report(prompt: false)
        guard accessibility.trusted else {
            throw ApplyError.accessibilityNotTrusted
        }

        let spaces = SpaceDiscovery.discover()
        guard spaces.capability == .supported else {
            throw ApplyError.spaceMembershipUnsupported(spaces.detail ?? "Space discovery unsupported")
        }

        let currentSpaceIDs = SpaceDiscovery.currentSpaceIDs(from: spaces)
        // Never restore onto an unrelated Space.
        guard transaction.spaceIDs.contains(where: { currentSpaceIDs.contains($0) }) else {
            throw ApplyError.spaceMembershipUnsupported(
                "Undo transaction belongs to another Space — switch back before undoing."
            )
        }

        let windowsReport = WindowDiscovery.discover(spaces: spaces)
        let candidates = SpaceUndoHistory.revalidate(
            transaction: transaction,
            windows: windowsReport.windows,
            currentSpaceIDs: currentSpaceIDs
        )
        guard !candidates.isEmpty else {
            throw ApplyError.nothingToUndo
        }

        let snapshot = UndoSnapshot(
            createdAt: transaction.createdAt,
            spaceIDs: transaction.spaceIDs,
            frames: transaction.previousFrames
        )
        let results = restore(snapshot: snapshot, windows: candidates)
        try history.markUndone(id: transaction.id)
        try UndoStore.clear()

        return ApplyReport(
            kind: "undo",
            mode: "undo",
            spaceCapability: spaces.capability,
            currentSpaceIDs: transaction.spaceIDs,
            workArea: LayoutRect(x: 0, y: 0, width: 0, height: 0),
            applied: results,
            rolledBack: false,
            detail: "Restored \(results.filter(\.success).count) window(s) for \(transaction.displayName)."
        )
    }

    private static func resolveTransaction(
        history: SpaceUndoHistory,
        spaceID: UInt64?,
        transactionID: UUID?
    ) throws -> UndoTransaction {
        if let transactionID {
            guard let tx = history.transaction(id: transactionID), tx.outcome == .succeeded else {
                throw ApplyError.nothingToUndo
            }
            return tx
        }
        if let spaceID, let tx = history.latest(for: spaceID) {
            return tx
        }
        if let current = SpaceDiscovery.currentSpaceIDs(from: SpaceDiscovery.discover()).first,
           let tx = history.latest(for: current)
        {
            return tx
        }
        // Legacy single-slot fallback.
        if let legacy = try UndoStore.load() {
            return UndoTransaction.make(
                spaceIDs: legacy.spaceIDs,
                previousFrames: legacy.frames,
                appliedLayout: nil,
                previousPolicy: nil
            )
        }
        throw ApplyError.nothingToUndo
    }

    @MainActor
    private static func restore(snapshot: UndoSnapshot, windows: [WindowInfo]) -> [FrameApplyResult] {
        let byID = Dictionary(uniqueKeysWithValues: windows.map { ($0.id, $0) })
        var results: [FrameApplyResult] = []
        for (id, frame) in snapshot.frames {
            guard let window = byID[id] else {
                results.append(
                    FrameApplyResult(
                        windowID: id,
                        requested: frame,
                        achieved: nil,
                        success: false,
                        detail: "window no longer present"
                    )
                )
                continue
            }
            results.append(WindowFrameApplicator.apply(windowID: id, pid: window.pid, frame: frame))
        }
        return results
    }
}
