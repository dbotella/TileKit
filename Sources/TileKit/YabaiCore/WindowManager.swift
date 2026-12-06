import Foundation

/// Managed window record — subset of yabai `struct window`.
public struct ManagedWindow: Equatable, Sendable, Codable {
    public var id: UInt32
    public var pid: pid_t
    public var appName: String
    public var title: String
    public var spaceID: UInt64?
    public var frame: LayoutRect
    public var isFloating: Bool
    public var isSticky: Bool
    public var isMinimized: Bool
    public var isManaged: Bool

    public init(
        id: UInt32,
        pid: pid_t,
        appName: String,
        title: String,
        spaceID: UInt64? = nil,
        frame: LayoutRect,
        isFloating: Bool = false,
        isSticky: Bool = false,
        isMinimized: Bool = false,
        isManaged: Bool = true
    ) {
        self.id = id
        self.pid = pid
        self.appName = appName
        self.title = title
        self.spaceID = spaceID
        self.frame = frame
        self.isFloating = isFloating
        self.isSticky = isSticky
        self.isMinimized = isMinimized
        self.isManaged = isManaged
    }
}

public struct WindowManagerFlushResult: Equatable, Sendable {
    public var planned: Int
    public var applied: Int
    public var failed: Int
    public var skipped: Int
    public var frames: [UInt32: LayoutRect]

    public init(
        planned: Int,
        applied: Int,
        failed: Int,
        skipped: Int,
        frames: [UInt32: LayoutRect]
    ) {
        self.planned = planned
        self.applied = applied
        self.failed = failed
        self.skipped = skipped
        self.frames = frames
    }
}

/// Runtime that reconciles discovery → SpaceView BSP → optional AX flush.
public final class WindowManager: @unchecked Sendable {
    public let spaceManager: SpaceManager
    public let rules: RuleEngine
    public let signals: SignalRegistry
    public let events: YabaiEventLoop

    public private(set) var windows: [UInt32: ManagedWindow] = [:]
    public var focusedWindowID: UInt32?
    public var dryRun: Bool

    public init(
        spaceManager: SpaceManager = SpaceManager(),
        rules: RuleEngine = RuleEngine(),
        signals: SignalRegistry = SignalRegistry(),
        events: YabaiEventLoop = YabaiEventLoop(),
        dryRun: Bool = true
    ) {
        self.spaceManager = spaceManager
        self.rules = rules
        self.signals = signals
        self.events = events
        self.dryRun = dryRun
    }

    /// Ingest a discovery snapshot and rebuild Space views.
    public func reconcile(
        windowsReport: WindowsReport,
        displays: [DisplayInfo],
        eligibleOnly: Bool = true
    ) {
        var next: [UInt32: ManagedWindow] = [:]
        let displayBounds = displays.first.map {
            LayoutRect(x: $0.frame.x, y: $0.frame.y, width: $0.frame.width, height: $0.frame.height)
        } ?? LayoutRect(x: 0, y: 0, width: 1440, height: 900)

        for info in windowsReport.windows {
            if eligibleOnly, info.eligibility != .eligible { continue }

            let context = RuleMatchContext(
                appName: info.ownerName,
                windowTitle: info.title ?? "",
                role: nil,
                subrole: nil
            )
            let manage = rules.shouldManage(context: context, defaultManage: true)
            let spaceID = info.spaceIDs?.first ?? windowsReport.currentSpaceIDs.first
            let managed = ManagedWindow(
                id: info.id,
                pid: info.pid,
                appName: info.ownerName,
                title: info.title ?? "",
                spaceID: spaceID,
                frame: LayoutRect(
                    x: info.frame.x,
                    y: info.frame.y,
                    width: info.frame.width,
                    height: info.frame.height
                ),
                isFloating: !manage,
                isManaged: manage
            )
            next[info.id] = managed

            if let sid = spaceID {
                let view = spaceManager.ensureView(spaceID: sid, displayBounds: displayBounds)
                if let display = displays.first(where: { displayContains($0, point: managed.frame) }) {
                    view.setDisplayBounds(
                        LayoutRect(
                            x: display.visibleFrame.x,
                            y: display.visibleFrame.y,
                            width: display.visibleFrame.width,
                            height: display.visibleFrame.height
                        )
                    )
                }
            }
        }

        let previousIDs = Set(windows.keys)
        let nextIDs = Set(next.keys)
        for added in nextIDs.subtracting(previousIDs) {
            events.post(YabaiEvent(kind: .windowCreated, windowID: added, spaceID: next[added]?.spaceID))
            signals.emit(.windowCreated, windowID: added, spaceID: next[added]?.spaceID)
        }
        for removed in previousIDs.subtracting(nextIDs) {
            events.post(YabaiEvent(kind: .windowDestroyed, windowID: removed, spaceID: windows[removed]?.spaceID))
            signals.emit(.windowDestroyed, windowID: removed, spaceID: windows[removed]?.spaceID)
        }
        events.drain()

        windows = next

        var bySpace: [UInt64: [UInt32]] = [:]
        for window in windows.values where window.isManaged && !window.isFloating && !window.isMinimized {
            guard let sid = window.spaceID else { continue }
            bySpace[sid, default: []].append(window.id)
        }
        for (sid, ids) in bySpace {
            let sorted = ids.sorted()
            if let view = spaceManager.view(for: sid) {
                view.reconcile(windowIDs: sorted)
            } else {
                let view = spaceManager.ensureView(spaceID: sid, displayBounds: displayBounds)
                view.reconcile(windowIDs: sorted)
            }
        }
    }

    public func plannedFrames(for spaceID: UInt64) -> [UInt32: LayoutRect] {
        spaceManager.view(for: spaceID)?.frames() ?? [:]
    }

    /// Compute BSP frames for all managed spaces; optionally apply via AX.
    @discardableResult
    public func flush(apply: Bool? = nil) -> WindowManagerFlushResult {
        let shouldApply = apply ?? !dryRun
        var allFrames: [UInt32: LayoutRect] = [:]
        for view in spaceManager.allViews() {
            for (id, frame) in view.frames() {
                allFrames[id] = frame
            }
        }

        var applied = 0
        var failed = 0
        var skipped = 0

        if shouldApply {
            for (id, frame) in allFrames {
                guard let window = windows[id], window.isManaged, !window.isFloating else {
                    skipped += 1
                    continue
                }
                let result = WindowFrameApplicator.apply(windowID: id, pid: window.pid, frame: frame)
                if result.success {
                    applied += 1
                    windows[id]?.frame = frame
                } else {
                    failed += 1
                }
            }
        } else {
            skipped = allFrames.count
        }

        return WindowManagerFlushResult(
            planned: allFrames.count,
            applied: applied,
            failed: failed,
            skipped: skipped,
            frames: allFrames
        )
    }

    public func focus(direction: YabaiDirection) -> UInt32? {
        guard let focused = focusedWindowID ?? windows.keys.sorted().first,
              let spaceID = windows[focused]?.spaceID,
              let view = spaceManager.view(for: spaceID),
              let next = view.session.findWindow(inDirection: direction, from: focused)
        else { return nil }
        focusedWindowID = next
        events.post(YabaiEvent(kind: .windowFocused, windowID: next, spaceID: spaceID))
        signals.emit(.windowFocused, windowID: next, spaceID: spaceID)
        events.drain()
        return next
    }

    public func focusCycle(forward: Bool) -> UInt32? {
        guard let focused = focusedWindowID ?? windows.keys.sorted().first,
              let spaceID = windows[focused]?.spaceID,
              let view = spaceManager.view(for: spaceID)
        else { return nil }
        let next = forward
            ? view.session.nextLeafWindowID(after: focused)
            : view.session.previousLeafWindowID(before: focused)
        guard let next else { return nil }
        focusedWindowID = next
        events.post(YabaiEvent(kind: .windowFocused, windowID: next, spaceID: spaceID))
        signals.emit(.windowFocused, windowID: next, spaceID: spaceID)
        events.drain()
        return next
    }

    public func swap(direction: YabaiDirection) -> Bool {
        guard let focused = focusedWindowID,
              let spaceID = windows[focused]?.spaceID,
              let view = spaceManager.view(for: spaceID),
              let other = view.session.findWindow(inDirection: direction, from: focused)
        else { return false }
        return view.session.swap(windowA: focused, windowB: other)
    }

    /// Topology-changing move (not a leaf-list exchange).
    public func warp(direction: YabaiDirection) -> Bool {
        guard let focused = focusedWindowID,
              let spaceID = windows[focused]?.spaceID,
              let view = spaceManager.view(for: spaceID)
        else { return false }
        return view.session.warp(focused, toward: direction)
    }

    @discardableResult
    public func adjustRatio(_ ratio: Double) -> Bool {
        guard let focused = focusedWindowID,
              let spaceID = windows[focused]?.spaceID,
              let view = spaceManager.view(for: spaceID)
        else { return false }
        let delta = ratio - 0.5
        return view.session.adjustFence(windowID: focused, direction: .east, delta: delta)
            || view.session.adjustFence(windowID: focused, direction: .south, delta: delta)
    }

    @discardableResult
    public func toggleZoom() -> Bool {
        guard let focused = focusedWindowID,
              let spaceID = windows[focused]?.spaceID,
              let view = spaceManager.view(for: spaceID)
        else { return false }
        if view.session.zoomedWindowID == focused {
            return view.session.zoom(nil)
        }
        return view.session.zoom(focused)
    }

    @discardableResult
    public func rotate(degrees: Int) -> Bool {
        guard let view = currentFocusedView() else { return false }
        view.session.rotate(degrees: degrees)
        return true
    }

    @discardableResult
    public func balance() -> Bool {
        guard let view = currentFocusedView() else { return false }
        view.session.balance()
        return true
    }

    @discardableResult
    public func equalize() -> Bool {
        guard let view = currentFocusedView() else { return false }
        view.session.equalize()
        return true
    }

    @discardableResult
    public func mirror(axis: BSPSplit) -> Bool {
        guard let view = currentFocusedView() else { return false }
        view.session.mirror(axis: axis)
        return true
    }

    private func currentFocusedView() -> SpaceView? {
        guard let focused = focusedWindowID,
              let spaceID = windows[focused]?.spaceID
        else { return nil }
        return spaceManager.view(for: spaceID)
    }

    private func displayContains(_ display: DisplayInfo, point frame: LayoutRect) -> Bool {
        let d = display.frame
        let cx = frame.x + frame.width / 2
        let cy = frame.y + frame.height / 2
        return cx >= d.x && cx <= d.x + d.width && cy >= d.y && cy <= d.y + d.height
    }
}
