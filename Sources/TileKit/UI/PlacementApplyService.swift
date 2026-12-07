import Foundation

public enum PlacementApplyMode: Equatable, Sendable {
    case snap
    case managedMain
    case unavailable
}

public struct PlacementApplyReport: Equatable, Sendable {
    public var action: PlacementAction
    public var success: Bool
    public var detail: String?
    public var mode: PlacementApplyMode
    /// Legacy alias — always false after 0.27 (detach is no longer the managed path).
    public var detached: Bool { false }

    public init(
        action: PlacementAction,
        success: Bool,
        detail: String? = nil,
        mode: PlacementApplyMode = .snap
    ) {
        self.action = action
        self.success = success
        self.detail = detail
        self.mode = mode
    }
}

/// Applies a placement action: free-desk snap, or managed `main-*` / monocle without detach.
@MainActor
public enum PlacementApplyService {
    @discardableResult
    public static func apply(
        _ action: PlacementAction,
        config: LayoutConfig = LayoutConfig(),
        windowID: UInt32? = nil,
        preferredPID: Int32? = nil,
        spaceManaged: Bool? = nil
    ) throws -> PlacementApplyReport {
        if let snap = action.snapAction {
            let target = PlacementCompassTarget(
                slot: slot(for: snap),
                sizeIndex: snap == .center ? 1 : 0
            )
            return try applyCompass(
                target,
                windowID: windowID,
                preferredPID: preferredPID,
                gap: config.gap,
                spaceManaged: spaceManaged
            )
        }
        guard let kind = action.onceLayout else {
            return PlacementApplyReport(
                action: action,
                success: false,
                detail: "Unsupported placement action"
            )
        }
        let report = try ApplyService.apply(
            options: ApplyService.Options(kind: kind, once: true, config: config)
        )
        let ok = !report.applied.isEmpty && !report.rolledBack
        return PlacementApplyReport(
            action: action,
            success: ok,
            detail: report.detail
        )
    }

    /// Compass apply: free Space → AX snap; tiled Space → main/pin (never float).
    /// - Parameter spaceManaged: Prefer the caller's known desk state. Avoids a status IPC
    ///   that can disagree with the HUD and cause a snap that the daemon immediately undoes.
    @discardableResult
    public static func applyCompass(
        _ target: PlacementCompassTarget,
        windowID: UInt32? = nil,
        preferredPID: Int32? = nil,
        gap: Double = 0,
        detachIfManaged: Bool = false,
        spaceManaged: Bool? = nil
    ) throws -> PlacementApplyReport {
        _ = detachIfManaged
        let action = target.placementAction
        let managed = spaceManaged ?? isCurrentSpaceManaged()

        if managed {
            return try applyManaged(
                target,
                action: action,
                windowID: windowID,
                preferredPID: preferredPID,
                gap: gap
            )
        }

        return try applySnap(
            target.snapAction,
            ratio: target.ratio,
            action: action,
            windowID: windowID,
            preferredPID: preferredPID
        )
    }

    private static func applyManaged(
        _ target: PlacementCompassTarget,
        action: PlacementAction,
        windowID: UInt32?,
        preferredPID: Int32?,
        gap: Double
    ) throws -> PlacementApplyReport {
        guard let plan = PlacementManagedPlan.resolve(target) else {
            return PlacementApplyReport(
                action: action,
                success: false,
                detail: "Quarters are unavailable on a tiled desk",
                mode: .unavailable
            )
        }

        guard AccessibilityTrust.report(prompt: false).trusted else {
            throw ApplyError.accessibilityNotTrusted
        }

        let windows = WindowDiscovery.discover().windows.filter {
            $0.eligibility == .eligible && ($0.onCurrentSpace == true || $0.onCurrentSpace == nil)
        }
        guard let front = RectangleSnapService.pickTarget(
            from: windows,
            windowID: windowID,
            preferredPID: preferredPID
        ) else {
            throw ApplyError.noEligibleWindows
        }

        guard case .layout(let kind, let ratio) = plan else {
            return PlacementApplyReport(
                action: action,
                success: false,
                detail: "Unsupported managed plan",
                mode: .unavailable
            )
        }

        guard ServiceController.status().running else {
            return PlacementApplyReport(
                action: action,
                success: false,
                detail: "daemon not running",
                mode: .managedMain
            )
        }

        let response = try UnixSocketClient.request(
            .applyDynamic(
                kind: kind.rawValue,
                gap: gap,
                ratio: ratio,
                mainApp: front.ownerName,
                frontmostPID: front.pid
            ),
            timeoutSeconds: 3
        )
        guard response.ok else {
            return PlacementApplyReport(
                action: action,
                success: false,
                detail: response.message,
                mode: .managedMain
            )
        }

        let pin = WindowOpsService.perform(
            .main(pinOnly: false),
            apply: true,
            target: WindowTarget(id: front.id)
        )

        return PlacementApplyReport(
            action: action,
            success: true,
            detail: pin.ok
                ? "\(kind.rawValue) · main=\(front.ownerName)"
                : "\(response.message); pin: \(pin.message)",
            mode: .managedMain
        )
    }

    private static func applySnap(
        _ snap: RectangleSnapAction,
        ratio: Double?,
        action: PlacementAction,
        windowID: UInt32?,
        preferredPID: Int32?
    ) throws -> PlacementApplyReport {
        guard AccessibilityTrust.report(prompt: false).trusted else {
            throw ApplyError.accessibilityNotTrusted
        }
        let displays = DisplayDiscovery.discover()
        let workArea = PreviewService.workAreaCG(from: displays)
        guard workArea.width > 0, workArea.height > 0 else {
            throw ApplyError.noEligibleWindows
        }

        let windows = WindowDiscovery.discover().windows.filter {
            $0.eligibility == .eligible && ($0.onCurrentSpace == true || $0.onCurrentSpace == nil)
        }
        guard let front = RectangleSnapService.pickTarget(
            from: windows,
            windowID: windowID,
            preferredPID: preferredPID
        ) else {
            throw ApplyError.noEligibleWindows
        }

        let current = LayoutRect(
            x: front.frame.x, y: front.frame.y,
            width: front.frame.width, height: front.frame.height
        )
        let frame: LayoutRect
        if let ratio {
            frame = RectangleSnap.frame(for: snap, ratio: ratio, in: workArea)
        } else {
            frame = RectangleSnap.frame(for: snap, in: workArea)
        }

        MaximizeService.history.rememberPreMaximize(windowID: front.id, frame: current)
        let result = WindowFrameApplicator.apply(
            windowID: front.id,
            pid: front.pid,
            frame: frame
        )
        return PlacementApplyReport(
            action: action,
            success: result.success,
            detail: result.detail,
            mode: .snap
        )
    }

    public static func displayLabel(for action: PlacementAction) -> String {
        L10n.keybindingAction(action.catalogID, chrome: .azerty)
    }

    public static func canApply(
        preferredPID: Int32? = nil,
        windowID: UInt32? = nil
    ) -> Bool {
        let windows = WindowDiscovery.discover().windows.filter {
            $0.eligibility == .eligible && ($0.onCurrentSpace == true || $0.onCurrentSpace == nil)
        }
        return RectangleSnapService.pickTarget(
            from: windows,
            windowID: windowID,
            preferredPID: preferredPID
        ) != nil
    }

    /// Current Space is under dynamic management (daemon session present).
    public static func isCurrentSpaceManaged() -> Bool {
        managedSpaceDTO() != nil
    }

    public static func managedLayoutKind() -> LayoutKind? {
        guard let managed = managedSpaceDTO() else { return nil }
        return LayoutKind(rawValue: managed.layout)
    }

    private static func managedSpaceDTO() -> ManagedSpaceDTO? {
        guard ServiceController.status().running else { return nil }
        guard let response = try? UnixSocketClient.request(.status, timeoutSeconds: 1.5),
              let payload = response.payloadJSON,
              let data = payload.data(using: .utf8),
              let report = try? JSONDecoder().decode(DaemonStatusReport.self, from: data)
        else {
            return nil
        }
        let current = SpaceDiscovery.currentSpaceIDs(from: SpaceDiscovery.discover())
        return report.managedSpaces.first { current.contains($0.spaceID) }
    }

    private static func slot(for snap: RectangleSnapAction) -> PlacementWheelSlot {
        switch snap {
        case .leftHalf: return .left
        case .rightHalf: return .right
        case .topHalf: return .top
        case .bottomHalf: return .bottom
        case .maximize, .center: return .center
        case .topLeft: return .topLeft
        case .topRight: return .topRight
        case .bottomLeft: return .bottomLeft
        case .bottomRight: return .bottomRight
        case .firstThird, .centerThird, .lastThird: return .left
        }
    }
}
