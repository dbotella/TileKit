import AppKit
import Foundation

/// Per-Space dynamic management session. Uses `LayoutRegistry` / `LayoutEngine`
/// and persistent `BSPSession` when the layout supports dynamic topology.
public final class DynamicTilingRuntime: @unchecked Sendable {
    private struct SpaceSession {
        var kind: LayoutKind
        var config: LayoutConfig
        var mainApp: String?
        var mainPin: MainWindowPin?
        /// Snapshot of frontmost PID at enable (selector steals focus otherwise).
        /// Wins over live frontmost on reconcile (`FrontmostPIDCapture.forReconcile`).
        /// Never stores TileKit’s own PID.
        var frontmostPID: Int32?
        var bsp: BSPSession?
        var lastFrames: [UInt32: LayoutRect] = [:]
        var windowCount: Int = 0
        /// Stable slot order: only membership changes move windows between cells.
        var stickyOrder = StickyWindowOrder()
        /// Windows detached by placement compass (excluded from tiling until unfloat).
        var floatingWindowIDs: Set<UInt32> = []
    }

    public let events = YabaiEventLoop()
    public let feedbackGuard = ApplyFeedbackGuard()
    public private(set) var metrics = RuntimeMetrics()
    public private(set) var isSuspended = false
    public var dryRun: Bool

    private var sessions: [UInt64: SpaceSession] = [:]
    private var coalescer: EventCoalescer!
    private let startedAt = Date()
    private var lastError: String?

    public init(dryRun: Bool = false) {
        self.dryRun = dryRun
        self.coalescer = EventCoalescer { [weak self] in
            // Weak → main → weak again: Swift 6.1 on Intel rejects sending `self`
            // into a main-actor closure from the coalescer callback.
            DispatchQueue.main.async { [weak self] in
                self?.reconcileAllUnlocked()
            }
        }
    }

    public var managedSpaceIDs: [UInt64] {
        Array(sessions.keys).sorted()
    }

    public func managedSpacesDTO() -> [ManagedSpaceDTO] {
        sessions.map { id, session in
            ManagedSpaceDTO(
                spaceID: id,
                layout: session.kind.rawValue,
                policy: ManagementPolicy.dynamic.rawValue,
                windowCount: session.windowCount
            )
        }
        .sorted { $0.spaceID < $1.spaceID }
    }

    @discardableResult
    public func enable(
        spaceID: UInt64,
        kind: LayoutKind,
        config: LayoutConfig,
        workArea: LayoutRect,
        mainApp: String? = nil,
        frontmostPID: Int32? = nil
    ) throws -> String {
        let descriptor = LayoutRegistry.descriptor(for: kind)
        guard descriptor.supportedPolicies.contains(.dynamic) else {
            throw ApplyError.spaceMembershipUnsupported(
                "layout '\(kind.rawValue)' does not support dynamic policy"
            )
        }
        let store = SpaceConfigStore.loadOrEmpty()
        let stored = store.config(for: spaceID)
        let resolvedMain = (mainApp ?? stored?.mainApp)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        // Never freeze TileKit itself as “frontmost” (selector/menu/wheel steal focus).
        let frozenFrontmost = FrontmostPIDCapture.usable(explicit: frontmostPID)
        var session = SpaceSession(
            kind: kind,
            config: config,
            mainApp: (resolvedMain?.isEmpty == false) ? resolvedMain : nil,
            mainPin: stored?.mainPin,
            frontmostPID: frozenFrontmost,
            bsp: nil,
            stickyOrder: StickyWindowOrder()
        )
        if descriptor.supportsDynamicTopology {
            session.bsp = BSPSession(
                workArea: workArea.inset(by: config.padding),
                gap: config.gap,
                splitRatio: config.mainRatio,
                autoBalance: true
            )
        }
        sessions[spaceID] = session
        scheduleReconcile()
        if let main = session.mainApp {
            return "dynamic \(kind.rawValue) on space \(spaceID) main=\(main)"
        }
        return "dynamic \(kind.rawValue) on space \(spaceID)"
    }

    @discardableResult
    public func disable(spaceID: UInt64?) -> String {
        if let spaceID {
            sessions.removeValue(forKey: spaceID)
            return "disabled space \(spaceID)"
        }
        let count = sessions.count
        sessions.removeAll()
        return "disabled \(count) managed space(s)"
    }

    public func handle(event: YabaiEvent) {
        metrics.eventsReceived += 1
        if feedbackGuard.shouldSuppress(windowID: event.windowID, kind: event.kind) {
            metrics.selfGeneratedSuppressed += 1
            return
        }
        events.post(event)
        events.drain()
        scheduleReconcile()
    }

    public func scheduleReconcile() {
        coalescer.note()
    }

    /// Immediate reconcile (tests / IPC apply). Serialized on main.
    @MainActor
    public func reconcileAll() {
        reconcileAllUnlocked()
    }

    /// Mutate daemon-owned layout state for a managed Space, flush frames, record Undo.
    @MainActor
    public func performWindowOp(_ payload: WindowOpIPC) -> WindowOpResult {
        let action: WindowOpsAction
        do {
            action = try payload.toAction()
        } catch {
            return WindowOpResult(ok: false, message: "invalid window op: \(error)")
        }

        let spaceID = payload.spaceID ?? currentManagedOrActiveSpaceID()
        guard let spaceID else {
            return WindowOpResult(ok: false, message: "current Space unavailable")
        }
        guard var session = sessions[spaceID] else {
            return WindowOpResult(
                ok: false,
                message: "space \(spaceID) is not managed — refuse window op (apply a dynamic layout first, or use --once)",
                spaceID: spaceID
            )
        }

        let spaces = SpaceDiscovery.discover()
        let windowsReport = WindowDiscovery.discover(spaces: spaces)
        let eligible = windowsReport.windows.filter {
            $0.eligibility == .eligible
                && ($0.spaceIDs?.contains(spaceID) == true
                    || ($0.onCurrentSpace == true
                        && SpaceDiscovery.currentSpaceIDs(from: spaces).contains(spaceID)))
        }
        let byID = Dictionary(uniqueKeysWithValues: eligible.map { ($0.id, $0) })
        let frontPID = FrontmostPIDCapture.forReconcile(
            session: session.frontmostPID,
            live: FrontmostPIDCapture.usable()
        )
        let displays = DisplayDiscovery.discover()
        let workArea = PreviewService.workAreaCG(from: displays)

        // Resolve optional target (0.18).
        let targetedID: UInt32?
        if let target = payload.target, !target.isEmpty {
            do {
                targetedID = try WindowTarget.resolve(
                    target,
                    windows: eligible,
                    frontmostPID: frontPID,
                    bundleIDForPID: ProcessBundleID.bundleID(for:)
                )
            } catch WindowTargetError.notFound {
                return WindowOpResult(
                    ok: false,
                    message: "target not found",
                    spaceID: spaceID,
                    errorCode: "target.not_found"
                )
            } catch WindowTargetError.ambiguous {
                return WindowOpResult(
                    ok: false,
                    message: "target ambiguous",
                    spaceID: spaceID,
                    errorCode: "target.ambiguous"
                )
            } catch {
                return WindowOpResult(ok: false, message: "\(error)", spaceID: spaceID)
            }
        } else {
            targetedID = nil
        }

        if case .float = action {
            let focusID = targetedID
                ?? eligible.first(where: { $0.pid == frontPID })?.id
                ?? session.stickyOrder.ids.first
            guard let focusID else {
                return WindowOpResult(ok: false, message: "no window to float", spaceID: spaceID)
            }
            session.floatingWindowIDs.insert(focusID)
            session.stickyOrder = StickyWindowOrder(
                ids: session.stickyOrder.ids.filter { $0 != focusID }
            )
            if let bsp = session.bsp {
                _ = bsp.remove(focusID)
            }
            sessions[spaceID] = session
            scheduleReconcile()
            reconcileAllUnlocked()
            return WindowOpResult(
                ok: true,
                message: "floated \(focusID)",
                focusedWindowID: focusID,
                spaceID: spaceID
            )
        }

        if case .unfloat = action {
            let focusID = targetedID
                ?? eligible.first(where: { $0.pid == frontPID })?.id
            guard let focusID else {
                return WindowOpResult(ok: false, message: "no window to unfloat", spaceID: spaceID)
            }
            session.floatingWindowIDs.remove(focusID)
            sessions[spaceID] = session
            scheduleReconcile()
            reconcileAllUnlocked()
            return WindowOpResult(
                ok: true,
                message: "unfloated \(focusID)",
                focusedWindowID: focusID,
                spaceID: spaceID
            )
        }

        if case .mainClear = action {
            let previousPin = session.mainPin
            let snapshotFrames = session.lastFrames
            session.mainPin = nil
            session.mainApp = nil
            // Clear both pin and preferred app — otherwise `tilectl main` keeps source `.app`.
            persistPin(
                spaceID: spaceID,
                pin: nil,
                mainApp: nil,
                clearPin: true,
                clearMainApp: true
            )
            if !dryRun {
                var history = SpaceUndoHistory.loadOrEmpty()
                try? history.append(
                    UndoTransaction.make(
                        spaceIDs: [spaceID],
                        previousFrames: snapshotFrames,
                        appliedLayout: session.kind.rawValue,
                        previousPolicy: "dynamic",
                        previousLayout: session.kind.rawValue,
                        kind: .windowOp,
                        previousMainPin: previousPin,
                        appliedMainPin: nil
                    )
                )
            }
            sessions[spaceID] = session
            scheduleReconcile()
            reconcileAllUnlocked()
            return WindowOpResult(ok: true, message: "main cleared", spaceID: spaceID)
        }

        if case .main(let pinOnly) = action {
            let focusID = targetedID
                ?? eligible.first(where: { $0.pid == frontPID })?.id
                ?? session.stickyOrder.ids.first
            guard let focusID, let window = byID[focusID] else {
                return WindowOpResult(ok: false, message: "no window to pin as main", spaceID: spaceID)
            }
            let previousPin = session.mainPin
            let snapshotFrames = session.lastFrames.isEmpty
                ? (session.bsp?.frames() ?? [:])
                : session.lastFrames
            let pin = MainWindowPin.from(
                window: window,
                bundleId: ProcessBundleID.bundleID(for: window.pid)
            )
            session.mainPin = pin
            session.mainApp = window.ownerName
            session.stickyOrder.promote(focusID)
            persistPin(spaceID: spaceID, pin: pin, mainApp: window.ownerName, clearPin: false)

            var needsFlush = false
            if !pinOnly {
                if let bsp = session.bsp {
                    bsp.primaryWindowID = focusID
                    _ = bsp.promoteToLargestLeaf(focusID)
                    needsFlush = true
                } else {
                    // Slot layouts: sticky promote + reconcile places orderKey 0.
                    needsFlush = true
                }
            }

            var applied = 0
            var failed = 0
            if needsFlush {
                let flush = flushSession(
                    spaceID: spaceID,
                    session: &session,
                    eligible: eligible,
                    workArea: workArea
                )
                applied = flush.applied
                failed = flush.failed
            }

            if !dryRun {
                var history = SpaceUndoHistory.loadOrEmpty()
                try? history.append(
                    UndoTransaction.make(
                        spaceIDs: [spaceID],
                        previousFrames: snapshotFrames,
                        appliedLayout: session.kind.rawValue,
                        previousPolicy: "dynamic",
                        previousLayout: session.kind.rawValue,
                        appliedGap: session.config.gap,
                        appliedRatio: session.config.mainRatio,
                        kind: .windowOp,
                        previousMainPin: previousPin,
                        appliedMainPin: pin
                    )
                )
            }

            sessions[spaceID] = session
            if !needsFlush {
                scheduleReconcile()
            }
            let suffix = needsFlush ? " · applied=\(applied) failed=\(failed)" : ""
            return WindowOpResult(
                ok: failed == 0,
                message: "main \(window.ownerName) id=\(focusID)\(pinOnly ? " (pin-only)" : "")\(suffix)",
                focusedWindowID: focusID,
                applied: applied,
                failed: failed,
                spaceID: spaceID
            )
        }

        guard let bsp = session.bsp else {
            return WindowOpResult(
                ok: false,
                message: "space \(spaceID) layout '\(session.kind.rawValue)' has no BSP tree — use main for slot layouts, or bsp for tree ops",
                spaceID: spaceID
            )
        }

        let focused = targetedID
            ?? eligible.first(where: { $0.pid == frontPID })?.id
            ?? bsp.firstLeafWindowID()
            ?? session.stickyOrder.ids.first
        guard let focused, bsp.contains(focused) else {
            return WindowOpResult(
                ok: false,
                message: "no focused window in managed BSP",
                spaceID: spaceID
            )
        }

        let snapshotFrames: [UInt32: LayoutRect] = {
            if !session.lastFrames.isEmpty { return session.lastFrames }
            return bsp.frames()
        }()

        var ok = true
        var message = ""
        var needsFlush = false
        var newFocused = focused

        switch action {
        case .focus(let direction):
            if let id = bsp.findWindow(inDirection: direction, from: focused) {
                newFocused = id
                message = "focused \(direction.cliName) → \(id)"
            } else {
                ok = false
                message = "no window \(direction.cliName)"
            }

        case .focusNext:
            if let id = bsp.nextLeafWindowID(after: focused) {
                newFocused = id
                message = "focused next → \(id)"
            } else {
                ok = false
                message = "no next window"
            }

        case .focusPrev:
            if let id = bsp.previousLeafWindowID(before: focused) {
                newFocused = id
                message = "focused prev → \(id)"
            } else {
                ok = false
                message = "no prev window"
            }

        case .swap(let direction):
            if let other = bsp.findWindow(inDirection: direction, from: focused),
               bsp.swap(windowA: focused, windowB: other)
            {
                message = "swapped \(direction.cliName)"
                needsFlush = true
            } else {
                ok = false
                message = "swap failed"
            }

        case .warp(let direction):
            if bsp.warp(focused, toward: direction) {
                message = "warped \(direction.cliName)"
                needsFlush = true
                session.stickyOrder = StickyWindowOrder(ids: bsp.orderedWindowIDs())
            } else {
                ok = false
                message = "warp failed"
            }

        case .ratio(let ratio):
            let delta = ratio - 0.5
            if bsp.adjustFence(windowID: focused, direction: .east, delta: delta)
                || bsp.adjustFence(windowID: focused, direction: .south, delta: delta)
            {
                message = "ratio \(ratio)"
                needsFlush = true
            } else {
                ok = false
                message = "ratio failed"
            }

        case .zoom:
            if bsp.zoomedWindowID == focused {
                ok = bsp.zoom(nil)
                message = ok ? "zoom off" : "zoom failed"
            } else {
                ok = bsp.zoom(focused)
                message = ok ? "zoom on \(focused)" : "zoom failed"
            }
            needsFlush = ok

        case .rotate(let degrees):
            bsp.rotate(degrees: degrees)
            message = "rotated \(degrees)"
            needsFlush = true

        case .balance:
            bsp.balance()
            message = "balanced"
            needsFlush = true

        case .equalize:
            bsp.equalize()
            message = "equalized"
            needsFlush = true

        case .mirrorVertical:
            bsp.mirror(axis: .vertical)
            message = "mirrored vertical"
            needsFlush = true
            session.stickyOrder = StickyWindowOrder(ids: bsp.orderedWindowIDs())

        case .mirrorHorizontal:
            bsp.mirror(axis: .horizontal)
            message = "mirrored horizontal"
            needsFlush = true
            session.stickyOrder = StickyWindowOrder(ids: bsp.orderedWindowIDs())

        case .main, .mainClear, .float, .unfloat:
            break // handled above
        }

        var applied = 0
        var failed = 0
        if needsFlush {
            let flush = flushSession(
                spaceID: spaceID,
                session: &session,
                eligible: eligible,
                workArea: workArea
            )
            applied = flush.applied
            failed = flush.failed
            if failed > 0 { ok = false }
            message += " · applied=\(applied) failed=\(failed)"

            if !dryRun, applied > 0, failed == 0 {
                var history = SpaceUndoHistory.loadOrEmpty()
                try? history.append(
                    UndoTransaction.make(
                        spaceIDs: [spaceID],
                        previousFrames: snapshotFrames,
                        appliedLayout: session.kind.rawValue,
                        previousPolicy: "dynamic",
                        previousLayout: session.kind.rawValue,
                        appliedGap: session.config.gap,
                        appliedRatio: session.config.mainRatio,
                        kind: .windowOp
                    )
                )
            }
        }

        sessions[spaceID] = session

        if !dryRun, let window = byID[newFocused] {
            _ = WindowFocusApplicator.raise(windowID: newFocused, pid: window.pid)
        }

        return WindowOpResult(
            ok: ok,
            message: message,
            focusedWindowID: newFocused,
            applied: applied,
            failed: failed,
            spaceID: spaceID
        )
    }

    @MainActor
    private func flushSession(
        spaceID: UInt64,
        session: inout SpaceSession,
        eligible: [WindowInfo],
        workArea: LayoutRect
    ) -> (applied: Int, failed: Int) {
        let byID = Dictionary(uniqueKeysWithValues: eligible.map { ($0.id, $0) })
        let frames: [UInt32: LayoutRect]
        if let bsp = session.bsp {
            frames = bsp.frames()
        } else {
            let layoutWindows = session.stickyOrder.ids.enumerated().map { index, id in
                LayoutWindow(id: id, orderKey: UInt64(index), minSize: .zero)
            }
            frames = LayoutEngine.compute(
                kind: session.kind,
                workArea: workArea,
                windows: layoutWindows,
                config: session.config
            ).frames
        }
        var applied = 0
        var failed = 0
        var appliedIDs: [UInt32] = []
        for (id, target) in frames {
            guard let window = byID[id] else { continue }
            if dryRun {
                session.lastFrames[id] = target
                applied += 1
                continue
            }
            let result = WindowFrameApplicator.apply(windowID: id, pid: window.pid, frame: target)
            if result.success {
                session.lastFrames[id] = target
                applied += 1
                appliedIDs.append(id)
            } else {
                failed += 1
                lastError = result.detail ?? "apply failed for \(id)"
                metrics.failedTransactions += 1
            }
        }
        if !appliedIDs.isEmpty {
            feedbackGuard.markApplied(appliedIDs)
        }
        sessions[spaceID] = session
        return (applied, failed)
    }

    private func persistPin(
        spaceID: UInt64,
        pin: MainWindowPin?,
        mainApp: String?,
        clearPin: Bool,
        clearMainApp: Bool = false
    ) {
        var store = SpaceConfigStore.loadOrEmpty()
        store.update(
            spaceID: spaceID,
            mainApp: mainApp,
            clearMainApp: clearMainApp,
            mainPin: pin,
            clearMainPin: clearPin
        )
        try? store.save()
    }

    /// Snapshot of resolved main for CLI `tilectl main`.
    @MainActor
    public func resolveMain(spaceID: UInt64?) -> MainWindowPin.Resolved {
        let sid = spaceID ?? currentManagedOrActiveSpaceID()
        let spaces = SpaceDiscovery.discover()
        let windows = WindowDiscovery.discover(spaces: spaces).windows
        guard let sid else {
            return MainWindowPin.Resolved(window: nil, source: .zorder, spaceID: nil)
        }
        let session = sessions[sid]
        let front = FrontmostPIDCapture.forReconcile(
            session: session?.frontmostPID,
            live: FrontmostPIDCapture.usable()
        )
        let store = SpaceConfigStore.loadOrEmpty().config(for: sid)
        return MainWindowPin.resolve(
            pin: session?.mainPin ?? store?.mainPin,
            mainApp: session?.mainApp ?? store?.mainApp,
            windows: windows,
            spaceID: sid,
            frontmostPID: front,
            bundleIDForPID: ProcessBundleID.bundleID(for:)
        )
    }

    public func snapshotMetrics(competing: [String] = []) -> RuntimeMetrics {
        var copy = metrics
        copy.managedSpaces = sessions.count
        copy.eventsCoalesced = coalescer.coalesced
        copy.selfGeneratedSuppressed = feedbackGuard.suppressedCount
        copy.uptimeSeconds = Date().timeIntervalSince(startedAt)
        copy.lastError = lastError
        copy.competingWindowManagers = competing
        return copy
    }

    @MainActor
    private func reconcileAllUnlocked() {
        let start = Date()
        defer {
            metrics.lastReconciliationMs = Date().timeIntervalSince(start) * 1000
            metrics.reconciliationCount += 1
        }

        guard !sessions.isEmpty else { return }

        let accessibility = AccessibilityTrust.report(prompt: false)
        guard accessibility.trusted || dryRun else {
            isSuspended = true
            lastError = "Accessibility not trusted — suspended"
            metrics.lastError = lastError
            return
        }

        let spaces = SpaceDiscovery.discover()
        guard spaces.capability == .supported else {
            isSuspended = true
            lastError = spaces.detail ?? "Space membership unsupported — suspended"
            metrics.lastError = lastError
            return
        }
        isSuspended = false

        let displays = DisplayDiscovery.discover()
        let workArea = PreviewService.workAreaCG(from: displays)
        let windowsReport = WindowDiscovery.discover(spaces: spaces)
        metrics.observedWindows = windowsReport.windows.count
        metrics.observedApplications = Set(windowsReport.windows.map(\.pid)).count

        let competing = WindowManagerProbe.detect().filter(\.running).map(\.name)

        for spaceID in Array(sessions.keys) {
            guard var session = sessions[spaceID] else { continue }
            let eligible = windowsReport.windows.filter {
                $0.eligibility == .eligible
                    && ($0.spaceIDs?.contains(spaceID) == true || ($0.onCurrentSpace == true && SpaceDiscovery.currentSpaceIDs(from: spaces).contains(spaceID)))
                    && !session.floatingWindowIDs.contains($0.id)
            }

            // Drop floated IDs that no longer exist.
            let liveIDs = Set(windowsReport.windows.map(\.id))
            session.floatingWindowIDs = session.floatingWindowIDs.intersection(liveIDs)

            // If we cannot confirm membership for any candidate, skip mutations for this Space.
            let uncertain = windowsReport.windows.contains {
                $0.eligibility == .eligible && $0.spaceIDs == nil && $0.onCurrentSpace == nil
            }
            if uncertain && spaces.capability != .supported {
                lastError = "uncertain Space membership — skipped space \(spaceID)"
                continue
            }

            // Session intention (captured at enable/apply) beats live focus.
            let liveFrontmost = FrontmostPIDCapture.usable()
            let resolvedFrontmost = FrontmostPIDCapture.forReconcile(
                session: session.frontmostPID,
                live: liveFrontmost
            )
            let resolvedPrimary = MainWindowPin.resolve(
                pin: session.mainPin,
                mainApp: session.mainApp,
                windows: eligible,
                spaceID: spaceID,
                frontmostPID: resolvedFrontmost,
                bundleIDForPID: ProcessBundleID.bundleID(for:)
            )
            let preference = MainWindowPreference(
                mainApp: session.mainApp,
                frontmostPID: session.frontmostPID
            )
            let preferred = MainWindowOrdering.layoutWindows(from: eligible, preference: preference)
            let preferredIDs = preferred.map(\.id)
            let primaryID = resolvedPrimary.window?.id ?? preferredIDs.first
            let stickyIDs = session.stickyOrder.reconcile(
                incoming: preferredIDs,
                primaryID: primaryID
            )
            let layoutWindows = stickyIDs.enumerated().map { index, id in
                LayoutWindow(id: id, orderKey: UInt64(index), minSize: .zero)
            }
            session.windowCount = layoutWindows.count

            let plan: LayoutPlan
            let descriptor = LayoutRegistry.descriptor(for: session.kind)
            if !descriptor.mutatesWindows {
                session.lastFrames = [:]
                sessions[spaceID] = session
                continue
            }

            if let bsp = session.bsp, descriptor.supportsDynamicTopology {
                bsp.setWorkArea(workArea.inset(by: session.config.padding))
                bsp.gap = session.config.gap
                bsp.splitRatio = session.config.mainRatio
                bsp.primaryWindowID = primaryID
                // Sticky order: insert only new IDs; never rebuild tree from focus order.
                // Primary leaf is never split (see BSPSession.insert).
                bsp.reconcile(with: stickyIDs)
                let frames = bsp.frames()
                plan = LayoutPlan(
                    kind: session.kind,
                    frames: frames,
                    unmatched: [],
                    orderedIDs: bsp.orderedWindowIDs()
                )
            } else {
                plan = LayoutEngine.compute(
                    kind: session.kind,
                    workArea: workArea,
                    windows: layoutWindows,
                    config: session.config
                )
            }

            let byID = Dictionary(uniqueKeysWithValues: eligible.map { ($0.id, $0) })
            var appliedIDs: [UInt32] = []
            for id in plan.orderedIDs {
                guard let target = plan.frames[id], let window = byID[id] else { continue }
                // Compare against the live discovered frame (not only last applied).
                // Otherwise manual move/resize would be ignored while lastFrames still matches the plan.
                let current = LayoutRect(
                    x: window.frame.x,
                    y: window.frame.y,
                    width: window.frame.width,
                    height: window.frame.height
                )
                if approximatelyEqual(current, target) {
                    session.lastFrames[id] = target
                    continue
                }
                if dryRun {
                    session.lastFrames[id] = target
                    continue
                }
                let result = WindowFrameApplicator.apply(windowID: id, pid: window.pid, frame: target)
                if result.success {
                    session.lastFrames[id] = target
                    appliedIDs.append(id)
                } else {
                    metrics.failedTransactions += 1
                    lastError = result.detail ?? "apply failed for \(id)"
                }
            }

            // Drop frames for windows that left.
            let live = Set(plan.frames.keys)
            session.lastFrames = session.lastFrames.filter { live.contains($0.key) }

            if !appliedIDs.isEmpty {
                feedbackGuard.markApplied(appliedIDs)
            }
            sessions[spaceID] = session
        }

        metrics = snapshotMetrics(competing: competing)
        metrics.lastError = lastError
    }

    private func approximatelyEqual(_ a: LayoutRect, _ b: LayoutRect, epsilon: Double = 2.0) -> Bool {
        abs(a.x - b.x) < epsilon
            && abs(a.y - b.y) < epsilon
            && abs(a.width - b.width) < epsilon
            && abs(a.height - b.height) < epsilon
    }

    private func currentManagedOrActiveSpaceID() -> UInt64? {
        let spaces = SpaceDiscovery.discover()
        let current = SpaceDiscovery.currentSpaceIDs(from: spaces)
        if let match = current.first(where: { sessions[$0] != nil }) {
            return match
        }
        return current.first ?? sessions.keys.sorted().first
    }
}
