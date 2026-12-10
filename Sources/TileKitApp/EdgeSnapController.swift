import AppKit
import TileKit

/// Main-thread edge-snap apply / preview (ADR 028 actions sink).
/// Snap Assist is owned by `SnapAssistController`.
@MainActor
final class EdgeSnapController {
    static let shared = EdgeSnapController()

    private weak var model: AppModel?
    private var lastPreviewZone: EdgeSnapZone?

    func attach(model: AppModel) {
        self.model = model
        SnapAssistController.shared.attach(model: model) { [weak self] windowID, zone, screen in
            self?.apply(windowID: windowID, zone: zone, screenAppKit: screen)
        }
        ModifierHoldMonitor.shared.onEdgeSnapPreview = { [weak self] zone, screenAppKit in
            self?.showPreview(zone: zone, screenAppKit: screenAppKit)
        }
        ModifierHoldMonitor.shared.onEdgeSnapHidePreview = { [weak self] in
            self?.hidePreview()
        }
        ModifierHoldMonitor.shared.onEdgeSnapApply = { [weak self] windowID, zone, screenAppKit in
            self?.apply(windowID: windowID, zone: zone, screenAppKit: screenAppKit)
        }
        ModifierHoldMonitor.shared.onEdgeSnapAssist = { [weak self] windowID, zone in
            self?.presentAssist(after: windowID, zone: zone)
        }
    }

    private func showPreview(zone: EdgeSnapZone, screenAppKit: LayoutRect) {
        guard lastPreviewZone != zone else { return }
        lastPreviewZone = zone
        let primaryMaxY = NSScreen.screens.map(\.frame.maxY).max() ?? 0
        let workCG = CoordinateConversion.cgRect(fromAppKit: screenAppKit, primaryMaxY: primaryMaxY)
        let managed = model?.isPlacementDeskManaged == true
        let scene: PlacementPreviewScene
        if managed {
            guard zone.isAvailableWhenManaged else {
                hidePreview()
                return
            }
            let siblingCount = max(0, (model?.previewWindowCount ?? 1) - 1)
            scene = PlacementCompassPreview.liveScene(
                target: zone.placementTarget,
                current: workCG,
                workArea: workCG,
                ownerName: "",
                siblingCount: siblingCount,
                managed: true,
                gap: model?.gap ?? 0
            )
        } else {
            let proposed = RectangleSnap.frame(for: zone.snapAction, in: workCG)
            scene = PlacementPreviewScene(
                current: proposed,
                proposed: proposed,
                ownerName: "",
                label: RectangleSnap.displayLabel(for: zone.snapAction)
            )
        }
        PlacementPreviewOverlayController.shared.show(scene: scene, primaryMaxY: primaryMaxY)
    }

    private func hidePreview() {
        lastPreviewZone = nil
        // Don't steal the Snap Assist fill preview.
        if SnapAssistController.shared.isPresented { return }
        PlacementPreviewOverlayController.shared.hide()
    }

    private func apply(windowID: UInt32, zone: EdgeSnapZone, screenAppKit: LayoutRect) {
        if !SnapAssistController.shared.isPresented {
            hidePreview()
        }
        guard let model else { return }
        guard model.accessibilityTrusted else { return }
        model.placementTargetWindowID = windowID
        model.placementTargetAvailable = true

        let managed = model.isPlacementDeskManaged
        do {
            if managed {
                try applyManaged(windowID: windowID, zone: zone, model: model)
            } else {
                try applyFree(windowID: windowID, zone: zone, screenAppKit: screenAppKit, model: model)
            }
            model.refreshSync(force: true)
        } catch {
            model.lastError = "\(error)"
            model.lastMessage = model.lastError
        }
    }

    private func applyManaged(windowID: UInt32, zone: EdgeSnapZone, model: AppModel) throws {
        guard zone.isAvailableWhenManaged else { return }
        let report = try PlacementApplyService.applyCompass(
            zone.placementTarget,
            windowID: windowID,
            preferredPID: nil,
            gap: model.gap,
            spaceManaged: true
        )
        var message = zone.placementTarget.shortLabel
        if report.mode == .managedMain, report.success {
            message += " · " + L10n.t(.placementPromotedHint)
        }
        model.lastMessage = message
        model.lastError = report.success ? "" : (report.detail ?? L10n.t(.snapFailed))
        if report.success {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
    }

    private func applyFree(
        windowID: UInt32,
        zone: EdgeSnapZone,
        screenAppKit: LayoutRect,
        model: AppModel
    ) throws {
        let primaryMaxY = NSScreen.screens.map(\.frame.maxY).max() ?? 0
        let workCG = CoordinateConversion.cgRect(fromAppKit: screenAppKit, primaryMaxY: primaryMaxY)
        let frame = RectangleSnap.frame(for: zone.snapAction, in: workCG)
        let windows = WindowDiscovery.discover().windows
        guard let win = windows.first(where: { $0.id == windowID }) else {
            model.lastError = L10n.t(.noWindowToPlace)
            model.lastMessage = model.lastError
            return
        }
        let current = LayoutRect(
            x: win.frame.x, y: win.frame.y,
            width: win.frame.width, height: win.frame.height
        )
        MaximizeService.history.rememberPreMaximize(windowID: windowID, frame: current)
        let result = WindowFrameApplicator.apply(
            windowID: windowID,
            pid: win.pid,
            frame: frame
        )
        model.lastMessage = RectangleSnap.displayLabel(for: zone.snapAction)
        model.lastError = result.success ? "" : (result.detail ?? L10n.t(.snapFailed))
        if result.success {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
    }

    private func presentAssist(after windowID: UInt32, zone: EdgeSnapZone) {
        guard let model, !model.isPlacementDeskManaged else { return }
        guard let fillZone = zone.snapAssistFillZone else { return }
        _ = fillZone
        let selfPID = ProcessInfo.processInfo.processIdentifier
        let windows = WindowDiscovery.discover().windows.filter {
            $0.eligibility == .eligible
                && $0.id != windowID
                && $0.pid != selfPID
                && ($0.onCurrentSpace == true || $0.onCurrentSpace == nil)
        }
        guard !windows.isEmpty else { return }
        let candidates = windows.prefix(9).map {
            SnapAssistCandidate(
                windowID: $0.id,
                ownerName: $0.ownerName,
                title: $0.title ?? "",
                pid: $0.pid
            )
        }
        let screen = assistScreenAppKit(for: windowID)
        SnapAssistController.shared.present(
            placedWindowID: windowID,
            placedZone: zone,
            screenAppKit: screen,
            candidates: Array(candidates)
        )
    }

    private func assistScreenAppKit(for windowID: UInt32) -> LayoutRect {
        let primaryMaxY = NSScreen.screens.map(\.frame.maxY).max() ?? 0
        if let frame = WindowUnderCursor.appKitFrame(windowID: windowID, primaryMaxY: primaryMaxY) {
            let screens = NSScreen.screens.map { s -> (NSScreen, LayoutRect) in
                let f = s.visibleFrame
                return (s, LayoutRect(x: f.minX, y: f.minY, width: f.width, height: f.height))
            }
            let cx = frame.x + frame.width / 2
            let cy = frame.y + frame.height / 2
            if let hit = screens.first(where: {
                cx >= $0.1.x && cx <= $0.1.x + $0.1.width
                    && cy >= $0.1.y && cy <= $0.1.y + $0.1.height
            }) {
                return hit.1
            }
        }
        let f = NSScreen.main?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return LayoutRect(x: f.minX, y: f.minY, width: f.width, height: f.height)
    }
}
