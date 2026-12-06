import ApplicationServices
import Darwin
import Foundation

/// Runtime-resolved private Accessibility helpers.
///
/// `_AXUIElementGetWindow` bridges AX elements to CGWindowIDs (same approach as
/// Rectangle / yabai). Soft-fails when the symbol is unavailable.
public final class PrivateAXBridge: @unchecked Sendable {
    public static let shared = PrivateAXBridge()

    public typealias GetWindowFn = @convention(c) (AXUIElement, UnsafeMutablePointer<UInt32>) -> AXError

    private let handle: UnsafeMutableRawPointer?
    public let getWindow: GetWindowFn?

    private init() {
        let paths = [
            "/System/Library/Frameworks/ApplicationServices.framework/Frameworks/HIServices.framework/HIServices",
            "/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices",
        ]
        var resolved: UnsafeMutableRawPointer?
        for path in paths {
            if let handle = dlopen(path, RTLD_LAZY) {
                resolved = handle
                break
            }
        }
        handle = resolved
        if let handle, let symbol = dlsym(handle, "_AXUIElementGetWindow") {
            getWindow = unsafeBitCast(symbol, to: GetWindowFn.self)
        } else {
            getWindow = nil
        }
    }

    public func windowID(for element: AXUIElement) -> UInt32? {
        guard let getWindow else { return nil }
        var wid: UInt32 = 0
        let status = getWindow(element, &wid)
        guard status == .success, wid != 0 else { return nil }
        return wid
    }
}
