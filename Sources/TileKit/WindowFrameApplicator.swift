import ApplicationServices
import CoreGraphics
import Foundation

public struct FrameApplyResult: Codable, Equatable, Sendable {
    public var windowID: UInt32
    public var requested: LayoutRect
    public var achieved: LayoutRect?
    public var success: Bool
    public var detail: String?

    public init(windowID: UInt32, requested: LayoutRect, achieved: LayoutRect?, success: Bool, detail: String?) {
        self.windowID = windowID
        self.requested = requested
        self.achieved = achieved
        self.success = success
        self.detail = detail
    }
}

/// AX move/resize — patterns from Rectangle `AccessibilityElement.setFrame`
/// (size → position → size), without importing Rectangle sources.
public enum WindowFrameApplicator {
    public static func resolveElement(pid: pid_t, windowID: UInt32) -> AXUIElement? {
        let app = AXUIElementCreateApplication(pid)
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value)
        guard status == .success, let windows = value as? [AXUIElement] else {
            return nil
        }

        for window in windows {
            if PrivateAXBridge.shared.windowID(for: window) == windowID {
                return window
            }
        }

        // Fallback: match by current CG frame when private AX bridge is unavailable.
        return matchByFrame(windows: windows, windowID: windowID)
    }

    public static func setFrame(_ element: AXUIElement, to rect: LayoutRect) -> LayoutRect? {
        let size = CGSize(width: rect.width, height: rect.height)
        let origin = CGPoint(x: rect.x, y: rect.y)

        // Rectangle-style three-step adjustment for display constraints.
        _ = setSize(element, size)
        _ = setPosition(element, origin)
        _ = setSize(element, size)

        return readFrame(element)
    }

    public static func readFrame(_ element: AXUIElement) -> LayoutRect? {
        guard let origin = copyPoint(element, attribute: kAXPositionAttribute as CFString),
              let size = copySize(element, attribute: kAXSizeAttribute as CFString)
        else {
            return nil
        }
        return LayoutRect(x: origin.x, y: origin.y, width: size.width, height: size.height)
    }

    public static func apply(
        windowID: UInt32,
        pid: pid_t,
        frame: LayoutRect
    ) -> FrameApplyResult {
        guard let element = resolveElement(pid: pid, windowID: windowID) else {
            return FrameApplyResult(
                windowID: windowID,
                requested: frame,
                achieved: nil,
                success: false,
                detail: "AX window element not found"
            )
        }
        let achieved = setFrame(element, to: frame)
        let success: Bool
        if let achieved {
            success = abs(achieved.x - frame.x) < 4
                && abs(achieved.y - frame.y) < 4
                && abs(achieved.width - frame.width) < 8
                && abs(achieved.height - frame.height) < 8
        } else {
            success = false
        }
        return FrameApplyResult(
            windowID: windowID,
            requested: frame,
            achieved: achieved,
            success: success,
            detail: success ? nil : "achieved frame differs from request"
        )
    }

    // MARK: - Private helpers

    private static func matchByFrame(windows: [AXUIElement], windowID: UInt32) -> AXUIElement? {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let info = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]],
              let entry = info.first(where: { ($0[kCGWindowNumber as String] as? NSNumber)?.uint32Value == windowID }),
              let bounds = entry[kCGWindowBounds as String] as? [String: Any]
        else {
            return nil
        }
        let target = LayoutRect(
            x: (bounds["X"] as? NSNumber)?.doubleValue ?? 0,
            y: (bounds["Y"] as? NSNumber)?.doubleValue ?? 0,
            width: (bounds["Width"] as? NSNumber)?.doubleValue ?? 0,
            height: (bounds["Height"] as? NSNumber)?.doubleValue ?? 0
        )
        for window in windows {
            guard let frame = readFrame(window) else { continue }
            if abs(frame.x - target.x) < 2,
               abs(frame.y - target.y) < 2,
               abs(frame.width - target.width) < 2,
               abs(frame.height - target.height) < 2 {
                return window
            }
        }
        return nil
    }

    private static func setPosition(_ element: AXUIElement, _ point: CGPoint) -> Bool {
        var value = point
        guard let ax = AXValueCreate(.cgPoint, &value) else { return false }
        return AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, ax) == .success
    }

    private static func setSize(_ element: AXUIElement, _ size: CGSize) -> Bool {
        var value = size
        guard let ax = AXValueCreate(.cgSize, &value) else { return false }
        return AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, ax) == .success
    }

    private static func copyPoint(_ element: AXUIElement, attribute: CFString) -> CGPoint? {
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute, &ref) == .success,
              let ax = ref,
              CFGetTypeID(ax) == AXValueGetTypeID()
        else {
            return nil
        }
        var point = CGPoint.zero
        guard AXValueGetValue(ax as! AXValue, .cgPoint, &point) else { return nil }
        return point
    }

    private static func copySize(_ element: AXUIElement, attribute: CFString) -> CGSize? {
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute, &ref) == .success,
              let ax = ref,
              CFGetTypeID(ax) == AXValueGetTypeID()
        else {
            return nil
        }
        var size = CGSize.zero
        guard AXValueGetValue(ax as! AXValue, .cgSize, &size) else { return nil }
        return size
    }
}
