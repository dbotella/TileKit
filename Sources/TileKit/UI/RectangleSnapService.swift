import AppKit
import Foundation

public struct RectangleSnapReport: Equatable, Sendable {
    public var windowID: UInt32
    public var action: RectangleSnapAction
    public var previous: LayoutRect
    public var achieved: LayoutRect?
    public var success: Bool
    public var detail: String?

    public init(
        windowID: UInt32,
        action: RectangleSnapAction,
        previous: LayoutRect,
        achieved: LayoutRect?,
        success: Bool,
        detail: String? = nil
    ) {
        self.windowID = windowID
        self.action = action
        self.previous = previous
        self.achieved = achieved
        self.success = success
        self.detail = detail
    }
}

/// Places one eligible window (Rectangle parity — does not tile the whole Space).
@MainActor
public enum RectangleSnapService {
    /// Last snap action per window — used to cycle ½ → ⅔ → ⅓ on repeat.
    private static var lastAction: [UInt32: RectangleSnapAction] = [:]

    @discardableResult
    public static func apply(
        _ action: RectangleSnapAction,
        windowID: UInt32? = nil,
        preferredPID: Int32? = nil
    ) throws -> RectangleSnapReport {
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
        guard let front = pickTarget(from: windows, windowID: windowID, preferredPID: preferredPID) else {
            throw ApplyError.noEligibleWindows
        }

        let current = LayoutRect(
            x: front.frame.x, y: front.frame.y,
            width: front.frame.width, height: front.frame.height
        )

        if action == .maximize {
            let report = try MaximizeService.toggle(
                windowID: front.id,
                pid: front.pid,
                current: current,
                workArea: workArea
            )
            lastAction[front.id] = .maximize
            return RectangleSnapReport(
                windowID: report.windowID,
                action: .maximize,
                previous: report.previous,
                achieved: report.achieved,
                success: report.success,
                detail: report.detail
            )
        }

        let target: LayoutRect
        if lastAction[front.id] == action,
           action == .leftHalf || action == .rightHalf || action == .topHalf || action == .bottomHalf
        {
            target = RectangleSnap.cycle(current: current, action: action, in: workArea)
        } else {
            target = RectangleSnap.frame(for: action, in: workArea)
        }

        MaximizeService.history.rememberPreMaximize(windowID: front.id, frame: current)
        let result = WindowFrameApplicator.apply(windowID: front.id, pid: front.pid, frame: target)
        lastAction[front.id] = action
        return RectangleSnapReport(
            windowID: front.id,
            action: action,
            previous: current,
            achieved: result.achieved,
            success: result.success,
            detail: result.detail
        )
    }

    public static func pickTarget(
        from windows: [WindowInfo],
        windowID: UInt32? = nil,
        preferredPID: Int32? = nil,
        excludingPID: Int32? = ProcessInfo.processInfo.processIdentifier
    ) -> WindowInfo? {
        if let windowID, let match = windows.first(where: { $0.id == windowID }) {
            return match
        }
        let filtered: [WindowInfo]
        if let excludingPID {
            filtered = windows.filter { $0.pid != excludingPID }
        } else {
            filtered = windows
        }
        if let preferredPID, let match = filtered.first(where: { $0.pid == preferredPID }) {
            return match
        }
        let frontPID = NSWorkspace.shared.frontmostApplication?.processIdentifier
        if let frontPID, frontPID != excludingPID,
           let match = filtered.first(where: { $0.pid == frontPID })
        {
            return match
        }
        return filtered.first
    }

    private static func pickFrontmost(from windows: [WindowInfo]) -> WindowInfo? {
        pickTarget(from: windows)
    }
}
