import AppKit
import ApplicationServices
import Foundation

/// Tracks frames before a green-button / maximize action for toggle-restore.
public struct MaximizeHistory: Equatable, Sendable {
    public var preMaximize: [UInt32: LayoutRect]

    public init(preMaximize: [UInt32: LayoutRect] = [:]) {
        self.preMaximize = preMaximize
    }

    public mutating func rememberPreMaximize(windowID: UInt32, frame: LayoutRect) {
        preMaximize[windowID] = frame
    }

    public func preMaximizeFrame(for windowID: UInt32) -> LayoutRect? {
        preMaximize[windowID]
    }

    public mutating func clear(windowID: UInt32) {
        preMaximize.removeValue(forKey: windowID)
    }

    public func shouldRestore(windowID: UInt32, current: LayoutRect, workArea: LayoutRect) -> Bool {
        guard preMaximize[windowID] != nil else { return false }
        return abs(current.x - workArea.x) <= 6
            && abs(current.y - workArea.y) <= 6
            && abs(current.width - workArea.width) <= 6
            && abs(current.height - workArea.height) <= 6
    }
}

public struct MaximizeReport: Equatable, Sendable {
    public var windowID: UInt32
    public var action: String
    public var previous: LayoutRect
    public var achieved: LayoutRect?
    public var success: Bool
    public var detail: String?

    public init(
        windowID: UInt32,
        action: String,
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

/// Single-window maximize into the display work area (Rectangle green-button semantics).
/// Does not enable Space tiling — only moves the target window.
@MainActor
public enum MaximizeService {
    public static var history = MaximizeHistory()

    nonisolated public static func targetFrame(workArea: LayoutRect) -> LayoutRect { workArea }

    nonisolated public static func approximatelyEqual(
        _ a: LayoutRect,
        _ b: LayoutRect,
        epsilon: Double = 6
    ) -> Bool {
        abs(a.x - b.x) <= epsilon
            && abs(a.y - b.y) <= epsilon
            && abs(a.width - b.width) <= epsilon
            && abs(a.height - b.height) <= epsilon
    }

    /// Maximize or restore the focused/frontmost eligible window on the current Space.
    public static func toggleFrontmost(skyLight: SkyLightBridge = .shared) throws -> MaximizeReport {
        guard AccessibilityTrust.report(prompt: false).trusted else {
            throw ApplyError.accessibilityNotTrusted
        }

        let displays = DisplayDiscovery.discover(skyLight: skyLight)
        let workArea = PreviewService.workAreaCG(from: displays)
        guard workArea.width > 0, workArea.height > 0 else {
            throw ApplyError.noEligibleWindows
        }

        let windows = WindowDiscovery.discover(skyLight: skyLight)
        let eligible = windows.windows.filter {
            $0.eligibility == .eligible && ($0.onCurrentSpace == true || $0.onCurrentSpace == nil)
        }
        guard let front = pickFrontmost(from: eligible) else {
            throw ApplyError.noEligibleWindows
        }

        let current = LayoutRect(
            x: front.frame.x,
            y: front.frame.y,
            width: front.frame.width,
            height: front.frame.height
        )
        return try toggle(
            windowID: front.id,
            pid: front.pid,
            current: current,
            workArea: workArea
        )
    }

    /// Maximize/restore a known window (menu / remembered frontmost path).
    public static func toggle(
        windowID: UInt32,
        pid: pid_t,
        current: LayoutRect,
        workArea: LayoutRect
    ) throws -> MaximizeReport {
        try toggle(windowID: windowID, pid: pid, current: current, workArea: workArea, element: nil)
    }

    /// Maximize/restore via an AX window element (green-button path).
    public static func toggle(element: AXUIElement, windowID: UInt32, pid: pid_t) throws -> MaximizeReport {
        guard AccessibilityTrust.report(prompt: false).trusted else {
            throw ApplyError.accessibilityNotTrusted
        }
        let displays = DisplayDiscovery.discover()
        let workArea = PreviewService.workAreaCG(from: displays)
        guard let current = WindowFrameApplicator.readFrame(element) else {
            throw ApplyError.noEligibleWindows
        }
        return try toggle(windowID: windowID, pid: pid, current: current, workArea: workArea, element: element)
    }

    private static func toggle(
        windowID: UInt32,
        pid: pid_t,
        current: LayoutRect,
        workArea: LayoutRect,
        element: AXUIElement? = nil
    ) throws -> MaximizeReport {
        if history.shouldRestore(windowID: windowID, current: current, workArea: workArea),
           let previous = history.preMaximizeFrame(for: windowID)
        {
            let achieved: LayoutRect?
            if let element {
                achieved = WindowFrameApplicator.setFrame(element, to: previous)
            } else {
                achieved = WindowFrameApplicator.apply(windowID: windowID, pid: pid, frame: previous).achieved
            }
            history.clear(windowID: windowID)
            return MaximizeReport(
                windowID: windowID,
                action: "restore",
                previous: current,
                achieved: achieved,
                success: achieved != nil,
                detail: achieved == nil ? "AX setFrame failed" : nil
            )
        }

        history.rememberPreMaximize(windowID: windowID, frame: current)
        let target = targetFrame(workArea: workArea)
        let achieved: LayoutRect?
        let success: Bool
        if let element {
            achieved = WindowFrameApplicator.setFrame(element, to: target)
            success = achieved != nil
        } else {
            let result = WindowFrameApplicator.apply(windowID: windowID, pid: pid, frame: target)
            achieved = result.achieved
            success = result.success
        }
        if !success {
            history.clear(windowID: windowID)
        }
        return MaximizeReport(
            windowID: windowID,
            action: "maximize",
            previous: current,
            achieved: achieved,
            success: success,
            detail: success ? nil : "AX setFrame failed"
        )
    }

    private static func pickFrontmost(from windows: [WindowInfo]) -> WindowInfo? {
        let frontPID = NSWorkspace.shared.frontmostApplication?.processIdentifier
        if let frontPID, let match = windows.first(where: { $0.pid == frontPID }) {
            return match
        }
        return windows.first
    }
}
