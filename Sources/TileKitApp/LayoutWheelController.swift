import AppKit
import TileKit

/// Orchestrates hold-⌃⌥ wheel: HUD + live preview + apply on release.
/// Mouse sector = pointer vs **HUD center** (petals match what you aim at).
/// Keyboard: layout-aware home row + Space, R, Tab, scroll, Return, Esc.
/// 0.14: corner-anchored HUD, peek quasimode, sketch cuts, Shift+scroll history.
@MainActor
final class LayoutWheelController {
    static let shared = LayoutWheelController()

    private var session: LayoutWheelSession?
    private var cancelled = false
    /// Screen-center where the HUD is drawn — also the mouse selection origin.
    private var hudCenter: NSPoint = .zero
    /// After a keyboard sector jump, ignore mouse until it moves away from this latch.
    private var mouseLatchPoint: NSPoint?
    private let mouseLatchSlop: CGFloat = 28
    private var keyChrome: WheelKeyChrome = .azerty
    private var idleHelpWork: DispatchWorkItem?
    private var showIdleHelp = false
    /// Pointer at wheel open — idle-help cancels only after leaving this spot.
    private var helpOrigin: NSPoint?
    private weak var model: AppModel?

    private var historyCursor = WheelHistoryCursor()
    private var sketch = LayoutSketch()
    private var sketchActive = false
    private var nextSketchAxis: LayoutSketchAxis = .vertical
    private var peeking = false
    private var peekSnapshot: [UInt32: (pid: pid_t, frame: LayoutRect)] = [:]
    private var modeBanner: String?
    /// Wheel opened by dragging a window into a Fitts corner (no ⌃⌥ hold).
    private var cornerDragSession = false
    private var sketchDragOrigin: NSPoint?

    func attach(model: AppModel) {
        self.model = model
        ModifierHoldMonitor.shared.onHoldBegan = { [weak self] in
            self?.begin(cornerDrag: false)
        }
        ModifierHoldMonitor.shared.onHoldMoved = { [weak self] point in
            self?.moved(to: point, isSeed: false)
        }
        ModifierHoldMonitor.shared.onHoldEnded = { [weak self] in
            self?.end(apply: true)
        }
        ModifierHoldMonitor.shared.onExpertApply = { [weak self] sector in
            self?.applyExpert(sector)
        }
        ModifierHoldMonitor.shared.onEscape = { [weak self] in
            self?.end(apply: false)
        }
        ModifierHoldMonitor.shared.onCycle = { [weak self] in
            self?.cycleRatio()
        }
        ModifierHoldMonitor.shared.onHistory = { [weak self] forward in
            self?.stepHistory(forward: forward)
        }
        ModifierHoldMonitor.shared.onRefine = { [weak self] in
            self?.cycleRefine()
        }
        ModifierHoldMonitor.shared.onCycleMain = { [weak self] forward in
            self?.cycleMain(forward: forward)
        }
        ModifierHoldMonitor.shared.onSelectSector = { [weak self] sector in
            self?.selectSector(sector)
        }
        ModifierHoldMonitor.shared.onConfirm = { [weak self] in
            self?.end(apply: true)
        }
        ModifierHoldMonitor.shared.onPanelChord = { [weak self] in
            self?.end(apply: false)
        }
        ModifierHoldMonitor.shared.onCancelClick = { [weak self] in
            self?.end(apply: false)
        }
        ModifierHoldMonitor.shared.onPeekChanged = { [weak self] active in
            self?.setPeeking(active)
        }
        ModifierHoldMonitor.shared.onSketchCut = { [weak self] in
            self?.cutSketch()
        }
        ModifierHoldMonitor.shared.onRectangleSnap = { [weak self] action, sizeIndex in
            self?.applyRectangleSnap(action, sizeIndex: sizeIndex)
        }
        ModifierHoldMonitor.shared.onShowZonePreview = { [weak self] action, sizeIndex in
            self?.showOneShotPreview(action, sizeIndex: sizeIndex)
        }
        ModifierHoldMonitor.shared.onHideZonePreview = { [weak self] in
            self?.hideOneShotPreview()
        }
        ModifierHoldMonitor.shared.onMainPin = { [weak self] in
            self?.model?.pinFrontmostAsMain()
        }
        ModifierHoldMonitor.shared.onStopTiling = { [weak self] in
            self?.end(apply: false)
            PlacementWheelController.shared.endWithoutApply()
            self?.model?.off(all: false)
        }
        ModifierHoldMonitor.shared.onCornerDragDwell = { [weak self] in
            self?.begin(cornerDrag: true)
        }
        LayoutWheelShieldController.shared.onClick = { [weak self] in
            ModifierHoldMonitor.shared.notePanelChord()
            self?.end(apply: false)
        }
    }

    /// Mouse-up ends a corner-drag wheel session (called from the event tap).
    func noteCornerDragMouseUp() {
        guard cornerDragSession else { return }
        end(apply: true)
    }

    func noteCornerDragMoved(_ point: NSPoint) {
        guard cornerDragSession, session != nil else { return }
        moved(to: point, isSeed: false)
    }

    func startMonitor() {
        ModifierHoldMonitor.shared.start()
        keyChrome = WheelKeyboardLayout.currentChrome()
        if let model {
            if ModifierHoldMonitor.shared.isEnabled {
                model.refreshHotkeyStatusChip()
            } else if let err = ModifierHoldMonitor.shared.lastError {
                model.lastMessage = err
            }
        }
    }

    func stopMonitor() {
        ModifierHoldMonitor.shared.stop()
        end(apply: false)
        PlacementWheelController.shared.endWithoutApply()
    }

    /// Used by ⌃⌥T so the panel opens without applying a wheel layout.
    func endWithoutApply() {
        end(apply: false)
    }

    private func begin(cornerDrag: Bool) {
        guard let model else { return }
        if SelectorPanelController.shared.isVisible {
            return
        }
        if session != nil { return }
        // ADR 028: never prompt AX or refreshSync during chord begin.
        guard model.accessibilityTrusted else { return }
        cancelled = false
        cornerDragSession = cornerDrag
        mouseLatchPoint = nil
        historyCursor = WheelHistoryCursor()
        sketch = LayoutSketch()
        sketchActive = false
        nextSketchAxis = .vertical
        sketchDragOrigin = nil
        peeking = false
        peekSnapshot = [:]
        modeBanner = nil
        recordGesture(cornerDrag ? "wheel.cornerDrag" : "wheel.begin")
        let intents = model.suggestedIntents.map(\.intent)
        let bootstrap = model.wheelMainBootstrap()
        let wheel = LayoutWheelSession(
            suggestions: intents,
            ratio: model.ratio,
            availableMains: bootstrap.mains,
            preferredMain: bootstrap.preferred,
            preferredEdge: model.resolvedMainEdge
        )
        session = wheel
        keyChrome = WheelKeyboardLayout.currentChrome()
        let pointer = NSEvent.mouseLocation
        hudCenter = Self.hudAnchor(near: pointer)
        if cornerDrag {
            modeBanner = L10n.t(.wheelCornerDragBanner)
        } else if Self.corner(near: pointer) != nil {
            modeBanner = L10n.t(.wheelCornerAnchoredBanner)
        } else {
            modeBanner = L10n.t(.pavingWheelBanner)
        }
        LayoutWheelShieldController.shared.show()
        helpOrigin = pointer
        LayoutWheelHUDController.shared.show(
            session: wheel,
            at: hudCenter,
            chrome: keyChrome,
            idleHelp: false,
            banner: modeBanner
        )
        scheduleIdleHelp()
        // Seed from current pointer vs HUD so the aimed petal is correct immediately.
        moved(to: pointer, isSeed: true)
    }

    private func scheduleIdleHelp() {
        idleHelpWork?.cancel()
        showIdleHelp = false
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.session != nil, !self.cancelled else { return }
            self.showIdleHelp = true
            if let wheel = self.session {
                LayoutWheelHUDController.shared.update(
                    session: wheel,
                    chrome: self.keyChrome,
                    idleHelp: true,
                    banner: self.modeBanner
                )
            }
        }
        idleHelpWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: work)
    }

    private func showOneShotPreview(_ action: RectangleSnapAction, sizeIndex: Int) {
        guard let model else { return }
        let managed = model.isPlacementDeskManaged
        let gap = model.gap
        let work = model.workArea
        guard work.width > 0 else { return }
        let primaryMaxY = NSScreen.screens.map(\.frame.maxY).max() ?? 0
        // Pure geometry off the main actor — overlay show returns to main (ADR 028).
        DispatchQueue.global(qos: .userInitiated).async {
            let ratio = ChordFSM.sizeRatio(for: sizeIndex)
            let frame = ChordFSM.cyclesSize(action)
                ? RectangleSnap.frame(for: action, ratio: ratio, in: work)
                : RectangleSnap.frame(for: action, in: work)
            let target = PlacementCompassTarget(
                slot: Self.slot(for: action),
                sizeIndex: ChordFSM.cyclesSize(action) ? sizeIndex : 0
            )
            let scene = PlacementCompassPreview.liveScene(
                target: target,
                current: frame,
                workArea: work,
                ownerName: "",
                siblingCount: 0,
                managed: managed,
                gap: gap
            )
            DispatchQueue.main.async {
                PlacementPreviewOverlayController.shared.show(scene: scene, primaryMaxY: primaryMaxY)
            }
        }
    }

    private func hideOneShotPreview() {
        PlacementPreviewOverlayController.shared.hide()
    }

    nonisolated private static func slot(for action: RectangleSnapAction) -> PlacementWheelSlot {
        switch action {
        case .leftHalf, .firstThird: return .left
        case .rightHalf, .lastThird: return .right
        case .topHalf: return .top
        case .bottomHalf: return .bottom
        case .topLeft: return .topLeft
        case .topRight: return .topRight
        case .bottomLeft: return .bottomLeft
        case .bottomRight: return .bottomRight
        case .maximize, .center, .centerThird: return .center
        }
    }

    /// Carbon `RegisterEventHotKey` path (ADR 029) — apply immediately with size index.
    func applyCarbonSnap(_ action: RectangleSnapAction, sizeIndex: Int) {
        applyRectangleSnap(action, sizeIndex: sizeIndex)
    }

    private func applyRectangleSnap(_ action: RectangleSnapAction, sizeIndex: Int = 0) {
        guard let model else { return }
        let placement = PlacementAction.from(snap: action)
        guard model.isPlacementEnabled(placement) else { return }
        guard !model.isBusy else {
            model.lastMessage = L10n.t(.operationInProgress)
            return
        }
        guard model.accessibilityTrusted else {
            // Cached trust only — never prompt from the chord path (ADR 028).
            return
        }
        // Cardinals with size index → compass apply (½/⅔/⅓) without AX until now.
        if ChordFSM.cyclesSize(action) {
            let target = PlacementCompassTarget(slot: Self.slot(for: action), sizeIndex: sizeIndex)
            model.capturePlacementTarget()
            model.applyPlacementCompass(target)
            recordGesture("snap.\(action.rawValue).\(sizeIndex)")
            return
        }
        do {
            let managed: Bool = {
                if let space = model.activeManaged {
                    let p = space.policy.lowercased()
                    return p != "unmanaged" && p != "off" && !p.isEmpty
                }
                return false
            }()
            let report = try PlacementApplyService.apply(
                placement,
                config: LayoutConfig(gap: model.gap, padding: .zero, mainRatio: model.ratio),
                spaceManaged: managed
            )
            recordGesture("snap.\(action.rawValue)")
            var message = PlacementApplyService.displayLabel(for: placement)
            if report.mode == .managedMain, report.success {
                message += " · " + L10n.t(.placementPromotedHint)
            }
            model.lastMessage = message
            model.lastError = report.success ? "" : (report.detail ?? L10n.t(.snapFailed))
            if report.success {
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            }
            model.refreshSync(force: true)
        } catch {
            model.lastError = UserFacingCopy.applyFailure("\(error)")
            model.lastMessage = model.lastError
        }
    }

    private func recordGesture(_ key: String) {
        var journal = GestureUsageJournal.loadOrEmpty()
        journal.record(key)
    }

    /// Display-side pointer callback. Selection is owned by ChordFSM (ADR 028);
    /// this only cancels idle help / sketch drag — no `updatePointer` rewrite.
    private func moved(to point: NSPoint, isSeed: Bool = false) {
        guard session != nil, !cancelled else { return }
        if historyCursor.current != nil { return }
        if sketchActive {
            handleSketchDrag(to: point, isSeed: isSeed)
            return
        }
        // Hold still 1s → help. Moving away from open point cancels it.
        if !isSeed, let origin = helpOrigin {
            let dx = point.x - origin.x
            let dy = point.y - origin.y
            if hypot(dx, dy) > 12 {
                idleHelpWork?.cancel()
                if showIdleHelp {
                    showIdleHelp = false
                    if let wheel = session {
                        refreshHUD(session: wheel)
                    }
                }
            }
        }
        // Seed at begin: keep session default petal; FSM pointer path drives aiming
        // when « Viser à la souris » is on (via updateHUD).
        _ = isSeed
    }

    private func selectSector(_ sector: LayoutWheelSector) {
        guard var wheel = session, !cancelled else { return }
        if historyCursor.current != nil {
            historyCursor.clear()
            modeBanner = nil
        }
        let changed = wheel.selectedSector != sector
        wheel.select(sector)
        session = wheel
        mouseLatchPoint = NSEvent.mouseLocation
        idleHelpWork?.cancel()
        showIdleHelp = false
        refreshHUD(session: wheel)
        refreshPreview()
        if changed {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
    }

    /// Marking-menu expert path: sector chosen before the HUD appeared.
    private func applyExpert(_ sector: LayoutWheelSector) {
        guard let model else { return }
        if SelectorPanelController.shared.isVisible { return }
        // Holding session already open → select + end (single apply).
        if session != nil {
            selectSector(sector)
            end(apply: true)
            return
        }
        guard model.accessibilityTrusted else { return }
        cancelled = false
        let bootstrap = model.wheelMainBootstrap()
        var wheel = LayoutWheelSession(
            suggestions: model.suggestedIntents.map(\.intent),
            ratio: model.ratio,
            availableMains: bootstrap.mains,
            preferredMain: bootstrap.preferred,
            preferredEdge: model.resolvedMainEdge
        )
        wheel.select(sector)
        session = wheel
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
        end(apply: true)
    }

    /// Visible-frame center, or corner-inset when the pointer sits in a Fitts corner.
    private static func hudAnchor(near point: NSPoint) -> NSPoint {
        let screen = NSScreen.screens.first { NSMouseInRect(point, $0.frame, false) }
            ?? NSScreen.main
            ?? NSScreen.screens.first
        let frame = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let rect = LayoutRect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height)
        if let zone = ScreenCornerZone.hit(x: point.x, y: point.y, in: rect, inset: 28) {
            let a = zone.anchor(in: rect, inset: 160)
            return NSPoint(x: a.x, y: a.y)
        }
        return NSPoint(x: frame.midX, y: frame.midY)
    }

    private static func corner(near point: NSPoint) -> ScreenCornerZone? {
        let screen = NSScreen.screens.first { NSMouseInRect(point, $0.frame, false) }
            ?? NSScreen.main
        guard let frame = screen?.visibleFrame else { return nil }
        let rect = LayoutRect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height)
        return ScreenCornerZone.hit(x: point.x, y: point.y, in: rect, inset: 28)
    }

    private func cycleRatio() {
        guard var wheel = session, !cancelled else { return }
        if historyCursor.current != nil {
            historyCursor.clear()
            modeBanner = nil
        }
        wheel.cycleRatio()
        session = wheel
        if let model, let r = wheel.selectedIntent.ratio {
            model.ratio = r
        }
        refreshHUD(session: wheel)
        refreshPreview()
    }

    private func cycleRefine() {
        guard var wheel = session, !cancelled else { return }
        wheel.cycleRefine()
        session = wheel
        if let model, let r = wheel.selectedIntent.ratio {
            model.ratio = r
        }
        refreshHUD(session: wheel)
        refreshPreview()
    }

    private func cycleMain(forward: Bool) {
        guard var wheel = session, !cancelled else { return }
        wheel.cycleMainApp(forward: forward)
        session = wheel
        if let model {
            model.setMainApp(wheel.mainApp)
        }
        refreshHUD(session: wheel)
        refreshPreview()
    }

    private func stepHistory(forward: Bool) {
        guard let model, session != nil, !cancelled else { return }
        if historyCursor.transactions.isEmpty, let sid = model.primarySpaceID {
            let txs = SpaceUndoHistory.loadOrEmpty().list(for: sid)
            historyCursor = WheelHistoryCursor(transactions: txs)
        }
        guard !historyCursor.transactions.isEmpty else {
            modeBanner = L10n.t(.wheelNoHistoryOnSpace)
            if let wheel = session { refreshHUD(session: wheel) }
            return
        }
        if peeking { setPeeking(false) }
        sketchActive = false
        let tx = historyCursor.step(forward: forward)
        if let tx {
            modeBanner = L10n.t(.wheelHistoryRestoreBanner, tx.appliedLayout ?? "?")
            showHistoryPreview(tx)
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        } else {
            modeBanner = nil
            refreshPreview()
        }
        if let wheel = session { refreshHUD(session: wheel) }
    }

    private func cutSketch() {
        guard session != nil, !cancelled else { return }
        if peeking { setPeeking(false) }
        if historyCursor.current != nil {
            historyCursor.clear()
        }
        sketchActive = true
        sketchDragOrigin = NSEvent.mouseLocation
        sketch.cut(axis: nextSketchAxis, ratio: 0.5, leafIndex: max(0, sketch.leafCount - 1))
        nextSketchAxis = nextSketchAxis == .vertical ? .horizontal : .vertical
        let retained = sketch.nearestIntent()?.displayLabel ?? "—"
        modeBanner = L10n.t(.wheelSketchCasesBanner, retained, sketch.leafCount)
        recordGesture("wheel.sketch")
        if let wheel = session { refreshHUD(session: wheel) }
        showSketchPreview()
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }

    /// Drag while sketching: axis follows dominant delta; ratio from pointer vs HUD.
    /// Adjusts a single split (2 leaves). Press X again to add another cut.
    private func handleSketchDrag(to point: NSPoint, isSeed: Bool) {
        guard !isSeed else {
            sketchDragOrigin = point
            return
        }
        let dx = point.x - hudCenter.x
        let dy = hudCenter.y - point.y
        guard hypot(dx, dy) > 20 else { return }
        let axis: LayoutSketchAxis = abs(dx) >= abs(dy) ? .vertical : .horizontal
        let ratio: Double
        if axis == .vertical {
            ratio = min(0.85, max(0.15, 0.5 + dx / 280))
        } else {
            ratio = min(0.85, max(0.15, 0.5 + dy / 280))
        }
        if sketch.leafCount <= 2 {
            sketch = LayoutSketch()
            sketch.cut(axis: axis, ratio: ratio, leafIndex: 0)
        }
        nextSketchAxis = axis == .vertical ? .horizontal : .vertical
        let retained = sketch.nearestIntent()?.displayLabel ?? "—"
        modeBanner = L10n.t(.wheelSketchRatioBanner, retained, Int(ratio * 100))
        if let wheel = session { refreshHUD(session: wheel) }
        showSketchPreview()
    }

    private func setPeeking(_ active: Bool) {
        guard session != nil, !cancelled else { return }
        if active == peeking { return }
        if active {
            if historyCursor.current != nil || sketchActive { return }
            // Overlay-only glance (0.15.2): never move real windows — crash-safe.
            peeking = true
            modeBanner = L10n.t(.wheelPeekHoldBanner)
            recordGesture("wheel.peek")
            if let wheel = session { refreshHUD(session: wheel) }
            refreshPreview()
            NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
        } else {
            peeking = false
            peekSnapshot = [:]
            if modeBanner == L10n.t(.wheelPeekHoldBanner) {
                modeBanner = nil
            }
            if let wheel = session { refreshHUD(session: wheel) }
            refreshPreview()
        }
    }

    private func end(apply: Bool) {
        if peeking {
            peeking = false
            peekSnapshot = [:]
        }
        let wheel = session
        let historyTX = historyCursor.current
        let sketchNow = sketchActive ? sketch : nil
        session = nil
        cornerDragSession = false
        mouseLatchPoint = nil
        idleHelpWork?.cancel()
        idleHelpWork = nil
        showIdleHelp = false
        helpOrigin = nil
        historyCursor = WheelHistoryCursor()
        sketch = LayoutSketch()
        sketchActive = false
        sketchDragOrigin = nil
        modeBanner = nil
        LayoutWheelShieldController.shared.hide()
        LayoutWheelHUDController.shared.hide()
        LayoutPreviewOverlayController.shared.hide()
        guard apply, !cancelled, let model else {
            cancelled = true
            return
        }
        if let historyTX {
            Task { @MainActor in
                do {
                    _ = try ApplyService.undo(spaceID: historyTX.primarySpaceID, transactionID: historyTX.id)
                    model.lastMessage = L10n.t(.wheelRestoredLayout, historyTX.appliedLayout ?? "layout")
                    model.refreshSync(force: true)
                } catch {
                    model.lastError = UserFacingCopy.applyFailure(L10n.t(.undoFailedDetail, "\(error)"))
                    model.lastMessage = model.lastError
                }
            }
            return
        }
        if let sketchNow, sketchNow.leafCount > 1, let intent = sketchNow.nearestIntent() {
            model.setMainApp(wheel?.mainApp)
            model.applyIntent(intent)
            return
        }
        guard let wheel else {
            cancelled = true
            return
        }
        model.setMainApp(wheel.mainApp)
        model.applyIntent(wheel.selectedIntent)
    }

    private func refreshHUD(session: LayoutWheelSession) {
        LayoutWheelHUDController.shared.show(
            session: session,
            at: hudCenter,
            chrome: keyChrome,
            idleHelp: showIdleHelp,
            banner: modeBanner
        )
    }

    private func currentPreviewReport() -> PreviewReport {
        guard let model, let wheel = session else {
            return PreviewReport(
                kind: "none",
                spaceCapability: .unsupported,
                currentSpaceIDs: [],
                workArea: .init(x: 0, y: 0, width: 0, height: 0),
                config: LayoutConfig(gap: 8, padding: .zero, mainRatio: 0.6),
                movedWindows: false,
                detail: nil,
                unmatched: [],
                entries: []
            )
        }
        let kind = wheel.selectedIntent.resolveAlias(
            config: LayoutConfig(gap: model.gap, padding: .zero, mainRatio: model.ratio)
        )
        return PreviewService.preview(
            options: PreviewOptions(
                kind: kind,
                json: false,
                ratio: wheel.selectedIntent.ratio ?? model.ratio,
                gap: model.gap,
                mainApp: wheel.mainApp ?? model.mainApp
            )
        )
    }

    private func refreshPreview() {
        guard let wheel = session else { return }
        if let tx = historyCursor.current {
            showHistoryPreview(tx)
            return
        }
        if sketchActive {
            showSketchPreview()
            return
        }
        let report = currentPreviewReport()
        let primaryMaxY = NSScreen.screens.map(\.frame.maxY).max() ?? 0
        LayoutPreviewOverlayController.shared.show(
            entries: report.entries,
            label: wheel.label,
            primaryMaxY: primaryMaxY,
            mainOwnerName: wheel.mainApp
        )
    }

    private func showHistoryPreview(_ tx: UndoTransaction) {
        let windows = WindowDiscovery.discover().windows
        let byID = Dictionary(uniqueKeysWithValues: windows.map { ($0.id, $0) })
        let entries: [PreviewEntry] = tx.previousFrames.compactMap { id, rect in
            guard let w = byID[id] else { return nil }
            let current = LayoutRect(
                x: w.frame.x, y: w.frame.y, width: w.frame.width, height: w.frame.height
            )
            return PreviewEntry(
                windowID: id,
                ownerName: w.ownerName,
                title: w.title,
                current: current,
                proposed: rect
            )
        }
        let primaryMaxY = NSScreen.screens.map(\.frame.maxY).max() ?? 0
        LayoutPreviewOverlayController.shared.show(
            entries: entries,
            label: L10n.t(.wheelHistoryChip, tx.appliedLayout ?? "layout"),
            primaryMaxY: primaryMaxY,
            mainOwnerName: nil
        )
    }

    private func showSketchPreview() {
        guard let model else { return }
        // Preview the disposition that will actually be applied (nearestIntent), not freehand cells.
        if let intent = sketch.nearestIntent() {
            let kind = intent.resolveAlias(
                config: LayoutConfig(gap: model.gap, padding: .zero, mainRatio: model.ratio)
            )
            let report = PreviewService.preview(
                options: PreviewOptions(
                    kind: kind,
                    json: false,
                    ratio: intent.ratio ?? model.ratio,
                    gap: model.gap,
                    mainApp: session?.mainApp ?? model.mainApp
                )
            )
            let primaryMaxY = NSScreen.screens.map(\.frame.maxY).max() ?? 0
            LayoutPreviewOverlayController.shared.show(
                entries: report.entries,
                label: L10n.t(.wheelSketchIntentLabel, intent.displayLabel),
                primaryMaxY: primaryMaxY,
                mainOwnerName: session?.mainApp
            )
            return
        }
        let report = WindowDiscovery.discover()
        let displays = DisplayDiscovery.discover()
        let work = PreviewService.workAreaCG(from: displays)
        let frames = sketch.frames(in: work, gap: model.gap)
        let eligible = report.windows.filter {
            $0.eligibility == .eligible && ($0.onCurrentSpace == true || $0.onCurrentSpace == nil)
        }
        let entries: [PreviewEntry] = zip(eligible, frames).map { window, proposed in
            PreviewEntry(
                windowID: window.id,
                ownerName: window.ownerName,
                title: window.title,
                current: LayoutRect(
                    x: window.frame.x, y: window.frame.y,
                    width: window.frame.width, height: window.frame.height
                ),
                proposed: proposed
            )
        }
        let primaryMaxY = NSScreen.screens.map(\.frame.maxY).max() ?? 0
        LayoutPreviewOverlayController.shared.show(
            entries: entries,
            label: L10n.t(.wheelSketchLeafCount, sketch.leafCount),
            primaryMaxY: primaryMaxY,
            mainOwnerName: nil
        )
    }
}
