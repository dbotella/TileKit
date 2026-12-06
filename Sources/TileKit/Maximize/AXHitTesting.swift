import ApplicationServices
import CoreGraphics
import Foundation

public enum AXHitTesting {
    public static func element(at cgPoint: CGPoint) -> AXUIElement? {
        let system = AXUIElementCreateSystemWide()
        var ref: AXUIElement?
        let status = AXUIElementCopyElementAtPosition(system, Float(cgPoint.x), Float(cgPoint.y), &ref)
        guard status == .success else { return nil }
        return ref
    }

    public static func role(of element: AXUIElement) -> String? {
        copyString(element, kAXRoleAttribute as CFString)
    }

    public static func subrole(of element: AXUIElement) -> String? {
        copyString(element, kAXSubroleAttribute as CFString)
    }

    /// Green traffic-light control: modern full-screen button (Rectangle intercepts this).
    public static func isEnlargeButton(_ element: AXUIElement) -> Bool {
        let sub = subrole(of: element) ?? ""
        return sub == (kAXFullScreenButtonSubrole as String)
            || sub == "AXFullScreenButton"
    }

    public static func frame(of element: AXUIElement) -> CGRect? {
        guard let origin = copyPoint(element, kAXPositionAttribute as CFString),
              let size = copySize(element, kAXSizeAttribute as CFString)
        else {
            return nil
        }
        return CGRect(x: origin.x, y: origin.y, width: size.width, height: size.height)
    }

    public static func windowElement(from element: AXUIElement) -> AXUIElement? {
        var current: AXUIElement? = element
        for _ in 0..<8 {
            guard let node = current else { return nil }
            if role(of: node) == (kAXWindowRole as String) {
                return node
            }
            var parent: CFTypeRef?
            let status = AXUIElementCopyAttributeValue(node, kAXParentAttribute as CFString, &parent)
            guard status == .success, let parent else { return nil }
            current = (parent as! AXUIElement)
        }
        return nil
    }

    public static func windowID(of window: AXUIElement) -> UInt32? {
        PrivateAXBridge.shared.windowID(for: window)
    }

    public static func pid(of element: AXUIElement) -> pid_t? {
        var pid: pid_t = 0
        let status = AXUIElementGetPid(element, &pid)
        return status == .success ? pid : nil
    }

    private static func copyString(_ element: AXUIElement, _ attribute: CFString) -> String? {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard status == .success else { return nil }
        return value as? String
    }

    private static func copyPoint(_ element: AXUIElement, _ attribute: CFString) -> CGPoint? {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard status == .success, let ax = value else { return nil }
        var point = CGPoint.zero
        guard AXValueGetValue(ax as! AXValue, .cgPoint, &point) else { return nil }
        return point
    }

    private static func copySize(_ element: AXUIElement, _ attribute: CFString) -> CGSize? {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard status == .success, let ax = value else { return nil }
        var size = CGSize.zero
        guard AXValueGetValue(ax as! AXValue, .cgSize, &size) else { return nil }
        return size
    }
}
