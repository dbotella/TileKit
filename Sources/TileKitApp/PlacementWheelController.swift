import AppKit
import SwiftUI
import TileKit

/// Placement compass (⌃⌥ / ⌃⌥⇧): free desk → snap; tiled desk → main/pin.
///
/// **Never touches AX / WindowDiscovery while the wheel chord is still down** —
/// that deadlocks with the CGEventTap (apply works, then the whole input stack freezes).
/// Preview uses a snapshot captured once at begin (CGWindowList), then pure geometry.
@MainActor
final class PlacementWheelController {
    static let shared = PlacementWheelController()

    private weak var model: AppModel?
    private var session: PlacementWheelSession?
    private var hudCenter: NSPoint = .zero
    private var cancelled = false
    private var managedBanner: String?
    private var isManagedDesk = false
    private var lastPublishedTarget: PlacementCompassTarget?
    /// Apply only after ⌃⌥ are up (see `noteChordIdle`).
    private var pendingApplyTarget: PlacementCompassTarget?
    /// Frozen at begin — no rediscovery on pointer moves.
    private var previewSnapshot: PreviewSnapshot?
    /// Eligible windows frozen at begin for Tab cycling (CG only — no AX).
    private var targetCandidates: [TargetCandidate] = []
    private var keyChrome: WheelKeyChrome = .azerty

    private struct PreviewSnapshot {
        var current: LayoutRect
        var ownerName: String
        var siblingCount: Int
        var workArea: LayoutRect
        var gap: Double
    }

    private struct TargetCandidate {
        var id: UInt32
        var pid: Int32
        var ownerName: String
        var frame: LayoutRect
    }

    func attach(model: AppModel) {
        self.model = model
        ModifierHoldMonitor.shared.onPlacementHoldBegan = { [weak self] in
            self?.begin()
        }
        ModifierHoldMonitor.shared.onPlacementHoldMoved = { [weak self] point in
            self?.moved(to: point)
        }
        ModifierHoldMonitor.shared.onPlacementHoldEnded = { [weak self] in
            self?.end(apply: true)
        }
        ModifierHoldMonitor.shared.onPlacementExpertApply = { [weak self] slot in
            self?.applyExpert(slot)
        }
        ModifierHoldMonitor.shared.onPlacementCycle = { [weak self] in
            self?.cycle()
        }
        ModifierHoldMonitor.shared.onPlacementEscape = { [weak self] in
            self?.end(apply: false)
        }
        ModifierHoldMonitor.shared.onPlacementSelectSlot = { [weak self] slot in
            self?.selectSlot(slot)
        }
        ModifierHoldMonitor.shared.onPlacementSelectTarget = { [weak self] target in
            self?.applyTarget(target)
        }
        ModifierHoldMonitor.shared.onPlacementCycleApp = { [weak self] forward in
            self?.cycleApp(forward: forward)
        }
    }

    func selectSlot(_ slot: PlacementWheelSlot) {
        guard var wheel = session else { return }
        wheel.select(slot)
        session = wheel
        publishIfNeeded(force: true)
    }

    func applyTarget(_ target: PlacementCompassTarget) {
        guard var wheel = session else { return }
        wheel.apply(target)
        session = wheel
        publishIfNeeded(force: true)
    }

    func endWithoutApply() {
        pendingApplyTarget = nil
        end(apply: false)
    }

    /// Called when ⌃⌥ chord is no longer active — safe moment for AX apply.
    func noteChordIdle() {
        flushPendingApply()
    }

    private func begin() {
        guard let model else { return }
        if session != nil {
            hideUI()
            session = nil
        }
        // ADR 028: cached trust only — never prompt / block during a chord.
        guard model.accessibilityTrusted else { return }
        cancelled = false
        pendingApplyTarget = nil
        keyChrome = WheelKeyboardLayout.currentChrome()
        isManagedDesk = model.isPlacementDeskManaged
        managedBanner = isManagedDesk ? L10n.t(.placementManagedBanner) : nil
        // Prefer IDs already tracked via NSWorkspace (0.22).
        if model.placementTargetWindowID == nil {
            model.capturePlacementTarget()
        }
        let wheel = PlacementWheelSession()
        let pointer = NSEvent.mouseLocation
        hudCenter = Self.hudAnchor(near: pointer)
        session = wheel
        lastPublishedTarget = nil
        previewSnapshot = nil
        targetCandidates = []
        LayoutPreviewOverlayController.shared.hide()
        PlacementPreviewOverlayController.shared.hide()
        // HUD immediately; CG snapshot joins asynchronously (ADR 028).
        PlacementWheelHUDController.shared.show(
            session: wheel,
            at: hudCenter,
            chrome: keyChrome,
            managedBanner: managedBanner,
            cornersDisabled: isManagedDesk
        )
        moved(to: pointer)
        model.lastMessage = L10n.t(.placementWheelActive)

        let windowID = model.placementTargetWindowID
        let pid = model.placementTargetPID
        let gap = model.gap
        let managed = isManagedDesk
        let workArea = model.workArea
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let pack = Self.captureTargets(
                windowID: windowID,
                preferredPID: pid,
                workArea: workArea,
                gap: gap
            )
            DispatchQueue.main.async {
                guard let self, self.session != nil else { return }
                self.targetCandidates = pack.candidates
                self.previewSnapshot = pack.snap
                self.isManagedDesk = managed
                if let owner = pack.snap?.ownerName {
                    self.model?.lastMessage = owner
                }
                self.publishIfNeeded(force: true)
            }
        }
    }

    private func cycleApp(forward: Bool) {
        guard session != nil, let model else { return }
        let ids = targetCandidates.map(\.id)
        guard let nextID = PlacementTargetCycling.nextID(
            current: model.placementTargetWindowID,
            among: ids,
            forward: forward
        ),
            let cand = targetCandidates.first(where: { $0.id == nextID })
        else { return }
        model.placementTargetWindowID = cand.id
        model.placementTargetPID = cand.pid
        model.placementTargetAvailable = true
        let workArea = previewSnapshot?.workArea ?? model.workArea
        let gap = previewSnapshot?.gap ?? model.gap
        previewSnapshot = PreviewSnapshot(
            current: cand.frame,
            ownerName: cand.ownerName,
            siblingCount: max(0, targetCandidates.count - 1),
            workArea: workArea,
            gap: gap
        )
        model.lastMessage = cand.ownerName
        publishIfNeeded(force: true)
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }

    /// Display-only — selection comes from ChordFSM `.updateHUD` → `selectSlot`.
    private func moved(to point: NSPoint) {
        _ = point
        guard session != nil else { return }
    }

    private func cycle() {
        guard var wheel = session else { return }
        wheel.cycleSize()
        session = wheel
        publishIfNeeded(force: true)
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }

    private func publishIfNeeded(force: Bool) {
        guard let wheel = session else { return }
        let target = wheel.target
        guard force || target != lastPublishedTarget else { return }
        lastPublishedTarget = target
        PlacementWheelHUDController.shared.update(
            session: wheel,
            chrome: keyChrome,
            managedBanner: managedBanner,
            cornersDisabled: isManagedDesk
        )
        updatePreview(target: target)
    }

    private func updatePreview(target: PlacementCompassTarget) {
        guard let snap = previewSnapshot else {
            PlacementPreviewOverlayController.shared.hide()
            return
        }
        let scene = PlacementCompassPreview.liveScene(
            target: target,
            current: snap.current,
            workArea: snap.workArea,
            ownerName: snap.ownerName,
            siblingCount: snap.siblingCount,
            managed: isManagedDesk,
            gap: snap.gap
        )
        let primaryMaxY = NSScreen.screens.map(\.frame.maxY).max() ?? 0
        PlacementPreviewOverlayController.shared.show(scene: scene, primaryMaxY: primaryMaxY)
    }

    private func applyExpert(_ slot: PlacementWheelSlot) {
        var wheel = session ?? PlacementWheelSession()
        wheel.select(slot)
        session = wheel
        end(apply: true)
    }

    private func end(apply: Bool) {
        let shouldApply = apply && !cancelled
        let wheel = session
        let model = self.model

        hideUI()
        session = nil
        managedBanner = nil
        isManagedDesk = false
        lastPublishedTarget = nil
        previewSnapshot = nil
        targetCandidates = []

        guard shouldApply, let model, let wheel else {
            cancelled = true
            pendingApplyTarget = nil
            return
        }
        cancelled = true
        pendingApplyTarget = wheel.target
        model.lastMessage = wheel.target.shortLabel + " · relâche ⌃⌥"
        // If chord already idle (normal key-release path), flush now; click path waits.
        flushPendingApply()
    }

    private func flushPendingApply() {
        guard let target = pendingApplyTarget, let model else { return }
        if Self.wheelChordStillDown() {
            return
        }
        pendingApplyTarget = nil
        // Keep Tab-selected target — only refresh if we never captured one.
        if model.placementTargetWindowID == nil {
            model.capturePlacementTarget()
        }
        model.applyPlacementCompass(target)
    }

    private static func wheelChordStillDown() -> Bool {
        let flags = NSEvent.modifierFlags
        return flags.contains(.control)
            && flags.contains(.option)
            && !flags.contains(.command)
    }

    private func hideUI() {
        PlacementWheelHUDController.shared.hide()
        PlacementPreviewOverlayController.shared.hide()
        LayoutPreviewOverlayController.shared.hide()
    }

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

    /// One-shot CGWindowList pack — safe off the main thread (no AX).
    nonisolated private static func captureTargets(
        windowID: UInt32?,
        preferredPID: Int32?,
        workArea: LayoutRect,
        gap: Double
    ) -> (candidates: [TargetCandidate], snap: PreviewSnapshot?) {
        let windows = WindowDiscovery.discover().windows.filter {
            $0.eligibility == .eligible && ($0.onCurrentSpace == true || $0.onCurrentSpace == nil)
        }
        let candidates: [TargetCandidate] = windows.map { win in
            TargetCandidate(
                id: win.id,
                pid: win.pid,
                ownerName: win.ownerName,
                frame: LayoutRect(
                    x: win.frame.x, y: win.frame.y,
                    width: win.frame.width, height: win.frame.height
                )
            )
        }
        guard workArea.width > 0, workArea.height > 0 else {
            return (candidates, nil)
        }
        let target: TargetCandidate?
        if let windowID, let match = candidates.first(where: { $0.id == windowID }) {
            target = match
        } else if let preferredPID, let match = candidates.first(where: { $0.pid == preferredPID }) {
            target = match
        } else {
            target = candidates.first
        }
        guard let target else { return (candidates, nil) }
        let snap = PreviewSnapshot(
            current: target.frame,
            ownerName: target.ownerName,
            siblingCount: max(0, candidates.count - 1),
            workArea: workArea,
            gap: gap
        )
        return (candidates, snap)
    }
}
