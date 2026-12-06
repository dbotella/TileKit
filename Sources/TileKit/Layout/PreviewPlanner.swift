import Foundation

public struct PreviewEntry: Codable, Equatable, Sendable {
    public var windowID: UInt32
    public var ownerName: String
    public var title: String?
    public var current: LayoutRect
    public var proposed: LayoutRect

    public init(windowID: UInt32, ownerName: String, title: String?, current: LayoutRect, proposed: LayoutRect) {
        self.windowID = windowID
        self.ownerName = ownerName
        self.title = title
        self.current = current
        self.proposed = proposed
    }
}

public struct PreviewReport: Codable, Equatable, Sendable {
    public var kind: String
    public var spaceCapability: SpaceCapability
    public var currentSpaceIDs: [UInt64]
    public var workArea: LayoutRect
    public var config: LayoutConfig
    public var movedWindows: Bool
    public var detail: String?
    public var unmatched: [UInt32]
    public var entries: [PreviewEntry]

    public init(
        kind: String,
        spaceCapability: SpaceCapability,
        currentSpaceIDs: [UInt64],
        workArea: LayoutRect,
        config: LayoutConfig,
        movedWindows: Bool,
        detail: String?,
        unmatched: [UInt32],
        entries: [PreviewEntry]
    ) {
        self.kind = kind
        self.spaceCapability = spaceCapability
        self.currentSpaceIDs = currentSpaceIDs
        self.workArea = workArea
        self.config = config
        self.movedWindows = movedWindows
        self.detail = detail
        self.unmatched = unmatched
        self.entries = entries
    }
}

public enum PreviewPlanner {
    public static func plan(
        kind: LayoutKind,
        windows: [WindowInfo],
        workArea: LayoutRect,
        config: LayoutConfig,
        spaceCapability: SpaceCapability,
        currentSpaceIDs: [UInt64],
        preference: MainWindowPreference = MainWindowPreference()
    ) -> PreviewReport {
        let eligible = windows.filter { window in
            guard window.eligibility == .eligible else { return false }
            if spaceCapability == .supported {
                return window.onCurrentSpace == true
            }
            return true
        }

        guard !eligible.isEmpty else {
            return PreviewReport(
                kind: kind.rawValue,
                spaceCapability: spaceCapability,
                currentSpaceIDs: currentSpaceIDs,
                workArea: workArea,
                config: config,
                movedWindows: false,
                detail: spaceCapability == .supported
                    ? "No eligible windows on the current Space."
                    : "No eligible windows discovered.",
                unmatched: [],
                entries: []
            )
        }

        let layoutWindows = MainWindowOrdering.layoutWindows(from: eligible, preference: preference)
        let plan = LayoutEngine.compute(
            kind: kind,
            workArea: workArea,
            windows: layoutWindows,
            config: config
        )

        let byID = Dictionary(uniqueKeysWithValues: eligible.map { ($0.id, $0) })
        var entries: [PreviewEntry] = []
        for id in plan.orderedIDs {
            guard let window = byID[id], let proposed = plan.frames[id] else { continue }
            entries.append(
                PreviewEntry(
                    windowID: id,
                    ownerName: window.ownerName,
                    title: window.title,
                    current: LayoutRect(
                        x: window.frame.x,
                        y: window.frame.y,
                        width: window.frame.width,
                        height: window.frame.height
                    ),
                    proposed: proposed
                )
            )
        }

        return PreviewReport(
            kind: kind.rawValue,
            spaceCapability: spaceCapability,
            currentSpaceIDs: currentSpaceIDs,
            workArea: workArea,
            config: config,
            movedWindows: false,
            detail: plan.unmatched.isEmpty ? nil : "Some windows could not be placed due to minimum size.",
            unmatched: plan.unmatched,
            entries: entries
        )
    }
}
