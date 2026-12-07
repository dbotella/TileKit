import Foundation

/// Single-window placement preview (not a tiling grid).
public struct PlacementPreviewScene: Equatable, Sendable {
    public var current: LayoutRect
    public var proposed: LayoutRect?
    public var ownerName: String
    public var label: String
    /// Other windows collapsed into one remainder block (managed desk only).
    public var remainderCount: Int
    public var remainderFrame: LayoutRect?
    public var unavailable: Bool

    public init(
        current: LayoutRect,
        proposed: LayoutRect?,
        ownerName: String,
        label: String,
        remainderCount: Int = 0,
        remainderFrame: LayoutRect? = nil,
        unavailable: Bool = false
    ) {
        self.current = current
        self.proposed = proposed
        self.ownerName = ownerName
        self.label = label
        self.remainderCount = remainderCount
        self.remainderFrame = remainderFrame
        self.unavailable = unavailable
    }
}

/// Builds a placement-only preview scene (target zone ± one grey remainder).
public enum PlacementCompassPreview {
    public static func scene(
        current: LayoutRect,
        proposed: LayoutRect,
        workArea: LayoutRect,
        ownerName: String,
        label: String,
        siblingCount: Int,
        managed: Bool,
        unavailable: Bool
    ) -> PlacementPreviewScene {
        if unavailable {
            return PlacementPreviewScene(
                current: current,
                proposed: nil,
                ownerName: ownerName,
                label: label,
                unavailable: true
            )
        }

        if managed, siblingCount > 0 {
            let remainder = complementaryFrame(workArea: workArea, main: proposed)
            return PlacementPreviewScene(
                current: current,
                proposed: proposed,
                ownerName: ownerName,
                label: label,
                remainderCount: siblingCount,
                remainderFrame: remainder
            )
        }

        return PlacementPreviewScene(
            current: current,
            proposed: proposed,
            ownerName: ownerName,
            label: label
        )
    }

    /// Live wheel preview from a compass aim + frozen window snapshot (no AX).
    public static func liveScene(
        target: PlacementCompassTarget,
        current: LayoutRect,
        workArea: LayoutRect,
        ownerName: String,
        siblingCount: Int,
        managed: Bool,
        gap: Double
    ) -> PlacementPreviewScene {
        let unavailable = managed && !PlacementManagedPlan.isAvailable(target)
        if unavailable {
            return scene(
                current: current,
                proposed: target.frame(in: workArea),
                workArea: workArea,
                ownerName: ownerName,
                label: L10n.t(.placementCornerUnavailable),
                siblingCount: 0,
                managed: false,
                unavailable: true
            )
        }

        if managed, let plan = PlacementManagedPlan.resolve(target) {
            let zones = managedZones(plan: plan, workArea: workArea, gap: gap)
            return PlacementPreviewScene(
                current: current,
                proposed: zones.main,
                ownerName: ownerName,
                label: target.shortLabel,
                remainderCount: siblingCount > 0 ? siblingCount : 0,
                remainderFrame: siblingCount > 0 ? zones.stack : nil
            )
        }

        return scene(
            current: current,
            proposed: target.frame(in: workArea),
            workArea: workArea,
            ownerName: ownerName,
            label: target.shortLabel,
            siblingCount: 0,
            managed: false,
            unavailable: false
        )
    }

    /// Main + stack frames for a managed compass plan (two-leaf stand-in).
    public static func managedZones(
        plan: PlacementManagedAction,
        workArea: LayoutRect,
        gap: Double
    ) -> (main: LayoutRect, stack: LayoutRect?) {
        guard case .layout(let kind, let ratio) = plan else {
            return (workArea, nil)
        }
        if kind == .monocle {
            return (workArea, nil)
        }
        let config = LayoutConfig(gap: gap, padding: .zero, mainRatio: ratio ?? 0.6)
        let intent = LayoutIntent.from(kind: kind, config: config)
        let windows = [
            LayoutWindow(id: 1, orderKey: 0, minSize: .zero),
            LayoutWindow(id: 2, orderKey: 1, minSize: .zero),
        ]
        let result = LayoutEngine.compute(
            intent: intent,
            workArea: workArea,
            windows: windows,
            config: config,
            planKind: kind
        )
        let main = result.frames[1] ?? workArea
        let stack = result.frames[2]
        return (main, stack)
    }

    /// Legacy helper used by older call sites; prefer `scene`.
    public static func entries(
        target: WindowInfo,
        proposed: LayoutRect,
        siblings: [WindowInfo],
        workArea: LayoutRect,
        layoutKind: LayoutKind?,
        config: LayoutConfig,
        detaching: Bool
    ) -> [PreviewEntry] {
        _ = layoutKind
        _ = config
        _ = detaching
        let current = LayoutRect(
            x: target.frame.x, y: target.frame.y,
            width: target.frame.width, height: target.frame.height
        )
        return [
            PreviewEntry(
                windowID: target.id,
                ownerName: target.ownerName,
                title: target.title,
                current: current,
                proposed: proposed
            )
        ]
    }

    /// Work-area complement of the main pane (axis-aligned; ignores gap).
    public static func complementaryFrame(workArea: LayoutRect, main: LayoutRect) -> LayoutRect? {
        let eps = 1.0
        // Left main → remainder on the right
        if abs(main.x - workArea.x) < eps,
           abs(main.y - workArea.y) < eps,
           abs(main.height - workArea.height) < eps,
           main.width + eps < workArea.width {
            return LayoutRect(
                x: main.x + main.width,
                y: workArea.y,
                width: workArea.width - main.width,
                height: workArea.height
            )
        }
        // Right main → remainder on the left
        if abs(main.maxX - workArea.maxX) < eps,
           abs(main.y - workArea.y) < eps,
           abs(main.height - workArea.height) < eps,
           main.width + eps < workArea.width {
            return LayoutRect(
                x: workArea.x,
                y: workArea.y,
                width: workArea.width - main.width,
                height: workArea.height
            )
        }
        // Top main → remainder below
        if abs(main.x - workArea.x) < eps,
           abs(main.y - workArea.y) < eps,
           abs(main.width - workArea.width) < eps,
           main.height + eps < workArea.height {
            return LayoutRect(
                x: workArea.x,
                y: main.y + main.height,
                width: workArea.width,
                height: workArea.height - main.height
            )
        }
        // Bottom main → remainder above
        if abs(main.x - workArea.x) < eps,
           abs(main.maxY - workArea.maxY) < eps,
           abs(main.width - workArea.width) < eps,
           main.height + eps < workArea.height {
            return LayoutRect(
                x: workArea.x,
                y: workArea.y,
                width: workArea.width,
                height: workArea.height - main.height
            )
        }
        // Monocle / full area — no remainder zone to draw
        if abs(main.width - workArea.width) < eps, abs(main.height - workArea.height) < eps {
            return nil
        }
        return nil
    }
}
