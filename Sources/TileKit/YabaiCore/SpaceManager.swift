import Foundation

/// Port of yabai `space_manager` — owns per-Space views and global defaults.
public final class SpaceManager: @unchecked Sendable {
    public var defaultLayout: SpaceLayoutMode = .bsp
    public var defaultGap: Double = 0
    public var defaultSplitRatio: Double = 0.5
    public var defaultAutoBalance: Bool = true
    public var defaultPaddingTop: Double = 0
    public var defaultPaddingBottom: Double = 0
    public var defaultPaddingLeft: Double = 0
    public var defaultPaddingRight: Double = 0

    private var views: [UInt64: SpaceView] = [:]

    public init() {}

    public func view(for spaceID: UInt64) -> SpaceView? {
        views[spaceID]
    }

    public func allViews() -> [SpaceView] {
        Array(views.values).sorted { $0.spaceID < $1.spaceID }
    }

    @discardableResult
    public func ensureView(spaceID: UInt64, displayBounds: LayoutRect) -> SpaceView {
        if let existing = views[spaceID] {
            existing.setDisplayBounds(displayBounds)
            return existing
        }
        let view = SpaceView(
            spaceID: spaceID,
            displayBounds: displayBounds,
            layout: defaultLayout,
            gap: defaultGap,
            splitRatio: defaultSplitRatio,
            autoBalance: defaultAutoBalance,
            paddingTop: defaultPaddingTop,
            paddingBottom: defaultPaddingBottom,
            paddingLeft: defaultPaddingLeft,
            paddingRight: defaultPaddingRight
        )
        views[spaceID] = view
        return view
    }

    public func removeView(spaceID: UInt64) {
        views.removeValue(forKey: spaceID)
    }

    public func setLayout(_ layout: SpaceLayoutMode, spaceID: UInt64) {
        views[spaceID]?.layout = layout
    }

    public func applyDefaultsToAll() {
        for view in views.values {
            view.layout = defaultLayout
            view.setGap(defaultGap)
            view.splitRatio = defaultSplitRatio
            view.autoBalance = defaultAutoBalance
            view.setPadding(
                top: defaultPaddingTop,
                bottom: defaultPaddingBottom,
                left: defaultPaddingLeft,
                right: defaultPaddingRight
            )
        }
    }
}
